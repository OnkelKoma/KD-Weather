--[[
    KD-Weather · server
    The server owns time and weather and shares them through one GlobalState key. The key only
    changes when something really changes (a new weather, a lock, a time jump): the clock is sent
    as a base + timestamp, and every client works out the current minute itself.
]]

local T, W = Config.Time, Config.Weather
local state                  -- { clock = {...}, regions = { [id] = { weather, locked } }, blackout }
local nextChange = {}        -- region id -> os.time() of the next automatic change
local lastSet = {}           -- src -> ms (rate limit)

local function now() return os.time() end

local function realMinutes()
    local t = os.date('*t')
    return t.hour * 60 + t.min + t.sec / 60
end

local function rollNext(id)
    local lo, hi = W.cycleMinutes[1] or 15, W.cycleMinutes[2] or W.cycleMinutes[1] or 30
    nextChange[id] = now() + math.random(math.floor(lo * 60), math.floor(math.max(lo, hi) * 60))
end

---------------------------------------------------------------------
-- State
---------------------------------------------------------------------
local saveQueued = false
local function save()
    if not W.persist or saveQueued then return end
    saveQueued = true
    SetTimeout(2000, function()
        saveQueued = false
        local c = state.clock
        SetResourceKvp('state', json.encode({
            minutes = Shared.minutes(c, now()), locked = c.locked,
            regions = state.regions, blackout = state.blackout,
        }))
    end)
end

local function push()
    GlobalState.kd_weather = state
    save()
end

local function setClock(minutes, locked)
    local real = T.realTime and not locked
    state.clock = {
        base = real and realMinutes() or (minutes % 1440),
        ts = now(),
        locked = locked == true,
        rate = real and 60 or T.secondsPerMinute,
    }
end

local function load()
    state = { regions = {}, blackout = Config.Blackout.enabled and Config.Blackout.start or false }
    local saved
    if W.persist then
        local ok, data = pcall(json.decode, GetResourceKvpString('state') or '')
        if ok and type(data) == 'table' then saved = data end
    end
    for _, r in ipairs(Config.Regions) do
        local s = saved and saved.regions and saved.regions[r.id]
        local weather = s and Shared.valid[s.weather] and s.weather or r.weather
        state.regions[r.id] = { weather = weather, locked = s and s.locked == true or false }
        rollNext(r.id)
    end
    if saved then
        if Config.Blackout.enabled then state.blackout = saved.blackout == true end
        setClock(tonumber(saved.minutes) or (T.hour * 60 + T.minute), saved.locked == true)
    else
        setClock(T.hour * 60 + T.minute, T.locked)
    end
    push()
end

---------------------------------------------------------------------
-- Automatic weather
---------------------------------------------------------------------
local function pickNext(region, current)
    local allowed = {}
    for _, w in ipairs(region.cycle or {}) do allowed[w] = true end
    local options = {}
    for _, w in ipairs(Config.Transitions[current] or {}) do
        if allowed[w] then options[#options + 1] = w end
    end
    if #options == 0 then options = region.cycle or { current } end
    if #options == 0 then return current end
    return options[math.random(#options)]
end

CreateThread(function()
    load()
    print(('^2[kd_weather]^7 %d regions · time %s · persist %s'):format(#Config.Regions,
        T.realTime and 'real clock' or (T.secondsPerMinute .. ' s per minute'), tostring(W.persist)))
    while true do
        Wait(10000)
        local t, changed = now(), false
        for _, r in ipairs(Config.Regions) do
            local s = state.regions[r.id]
            if t >= (nextChange[r.id] or 0) then
                rollNext(r.id)
                if not s.locked and (Config.RegionsEnabled or r.index == 1) then
                    local w = pickNext(r, s.weather)
                    if w ~= s.weather then s.weather, changed = w, true end
                end
            end
        end
        -- real-time mode: re-anchor once in a while so the clock never drifts
        if T.realTime and not state.clock.locked and t - state.clock.ts > 3600 then
            setClock(0, false)
            changed = true
        end
        if changed then push() end
    end
end)

---------------------------------------------------------------------
-- Access
---------------------------------------------------------------------
local discordIds = {}
for _, id in ipairs(Config.Access.discord or {}) do discordIds['discord:' .. tostring(id)] = true end

local ESX, QB
local function frameworkGroup(src, group)
    if GetResourceState('es_extended') == 'started' then
        ESX = ESX or exports.es_extended:getSharedObject()
        local x = ESX.GetPlayerFromId(src)
        if x and x.getGroup and x.getGroup() == group then return true end
    end
    if GetResourceState('qb-core') == 'started' and GetResourceState('qbx_core') ~= 'started' then
        QB = QB or exports['qb-core']:GetCoreObject()
        local ok, has = pcall(QB.Functions.HasPermission, src, group)
        if ok and has then return true end
    end
    -- Qbox / plain servers: ace groups (add_principal identifier.x group.admin)
    return IsPlayerAceAllowed(src, 'group.' .. group) == true
end

local function allowed(src)
    if src == 0 then return true end
    local A = Config.Access
    if A.everyone then return true end
    if A.ace and IsPlayerAceAllowed(src, A.ace) then return true end
    local discord = GetPlayerIdentifierByType(src, 'discord')
    if discord and discordIds[discord] then return true end
    for _, g in ipairs(A.groups or {}) do
        if frameworkGroup(src, g) then return true end
    end
    return false
end

lib.callback.register('kd_weather:canUse', function(src) return allowed(src) end)

---------------------------------------------------------------------
-- Changes
---------------------------------------------------------------------
local function logChange(src, what)
    print(('[kd_weather] %s: %s'):format(src == 0 and 'console' or ('%s (%d)'):format(GetPlayerName(src) or '?', src), what))
    local hook = GetConvar('kd_weather_webhook', '')
    if hook ~= '' and src ~= 0 then
        PerformHttpRequest(hook, function() end, 'POST', json.encode({
            username = 'KD-Weather',
            embeds = { { title = what, description = ('%s · %s'):format(GetPlayerName(src) or '?', GetPlayerIdentifierByType(src, 'license') or '?'), color = 0x6fe3ff } },
        }), { ['Content-Type'] = 'application/json' })
    end
end

-- data = { hour, minute } | { timeLocked } | { region, weather } | { region, locked } | { blackout }
local function apply(src, data)
    local what = {}
    if data.hour ~= nil then
        local h, m = tonumber(data.hour), tonumber(data.minute) or 0
        if not h or h < 0 or h > 23 or m < 0 or m > 59 then return false end
        setClock(math.floor(h) * 60 + math.floor(m), state.clock.locked)
        what[#what + 1] = ('time %02d:%02d'):format(h, m)
    end
    if data.timeLocked ~= nil then
        local lock = data.timeLocked == true
        setClock(Shared.minutes(state.clock, now()), lock)
        what[#what + 1] = lock and 'time frozen' or 'time running'
    end
    if data.region ~= nil then
        local targets = {}
        if data.region == 'all' then
            for id in pairs(state.regions) do targets[#targets + 1] = id end
        elseif type(data.region) == 'string' and state.regions[data.region] then
            targets[1] = data.region
        else
            return false
        end
        if data.weather ~= nil then
            if not Shared.valid[data.weather] then return false end
            for _, id in ipairs(targets) do
                state.regions[id].weather = data.weather
                rollNext(id)
            end
            what[#what + 1] = ('%s weather %s'):format(data.region, data.weather)
        end
        if data.locked ~= nil then
            for _, id in ipairs(targets) do state.regions[id].locked = data.locked == true end
            what[#what + 1] = ('%s %s'):format(data.region, data.locked and 'locked' or 'unlocked')
        end
    end
    if data.blackout ~= nil and Config.Blackout.enabled then
        state.blackout = data.blackout == true
        what[#what + 1] = state.blackout and 'blackout on' or 'blackout off'
    end
    if #what == 0 then return false end
    push()
    logChange(src, table.concat(what, ', '))
    return true
end

RegisterNetEvent('kd_weather:set', function(data)
    local src = source
    if type(data) ~= 'table' or not allowed(src) then return end
    local t = GetGameTimer()
    if lastSet[src] and t - lastSet[src] < 250 then return end
    lastSet[src] = t
    apply(src, data)
end)

AddEventHandler('playerDropped', function() lastSet[source] = nil end)

---------------------------------------------------------------------
-- Console / exports
---------------------------------------------------------------------
-- kdweather <region|all> <WEATHER>  ·  kdtime <hour> [minute]  ·  kdtime freeze|run
RegisterCommand('kdweather', function(src, args)
    if src ~= 0 then return end
    local region, weather = args[1], args[2] and args[2]:upper()
    if not apply(0, { region = region, weather = weather }) then
        print('usage: kdweather <' .. table.concat((function()
            local ids = {}
            for _, r in ipairs(Config.Regions) do ids[#ids + 1] = r.id end
            return ids
        end)(), '|') .. '|all> <WEATHER>')
    end
end, true)

RegisterCommand('kdtime', function(src, args)
    if src ~= 0 then return end
    if args[1] == 'freeze' or args[1] == 'run' then
        apply(0, { timeLocked = args[1] == 'freeze' })
    elseif not apply(0, { hour = args[1], minute = args[2] }) then
        print('usage: kdtime <hour> [minute] | kdtime freeze | kdtime run')
    end
end, true)

exports('SetWeather', function(region, weather) return apply(0, { region = region or 'all', weather = weather }) end)
exports('SetTime', function(hour, minute) return apply(0, { hour = hour, minute = minute or 0 }) end)
exports('LockWeather', function(region, locked) return apply(0, { region = region or 'all', locked = locked ~= false }) end)
exports('FreezeTime', function(frozen) return apply(0, { timeLocked = frozen ~= false }) end)
exports('SetBlackout', function(on) return apply(0, { blackout = on == true }) end)
exports('GetWeather', function(region)
    local s = state.regions[region or Config.Regions[1].id]
    return s and s.weather
end)
exports('GetTime', function()
    local m = Shared.minutes(state.clock, now())
    return math.floor(m / 60), math.floor(m % 60)
end)
