--[[
    KD-Weather · client
    Follows the server's state (GlobalState.kd_weather). The clock is worked out locally from the
    shared timestamp, and the weather is the one of the region the player is in right now.
]]

local state = GlobalState.kd_weather
local ready, paused = false, false
local region = Config.Regions[1].id
local applied            -- weather currently set on this client
local appliedBlackout

local function now() return GetCloudTimeAsInt() end

local function wanted()
    if not state or not state.regions then return nil end
    local r = state.regions[region] or state.regions[Config.Regions[1].id]
    return r and r.weather
end

AddStateBagChangeHandler('kd_weather', 'global', function(_, _, value)
    if type(value) == 'table' then state = value end
end)

---------------------------------------------------------------------
-- Applying
---------------------------------------------------------------------
local function setWeather(w, instant)
    applied = w
    ClearOverrideWeather()
    ClearWeatherTypePersist()
    if instant then
        SetWeatherTypeNowPersist(w)
        SetWeatherTypeNow(w)
    else
        SetWeatherTypeOvertimePersist(w, Config.Weather.transition + 0.0)
        local token = w
        SetTimeout(Config.Weather.transition * 1000, function()
            if applied ~= token or paused then return end
            SetWeatherTypePersist(w)
            SetWeatherTypeNow(w)
            SetWeatherTypeNowPersist(w)
        end)
    end
    local snow = w == 'XMAS' or w == 'SNOW' or w == 'BLIZZARD' or w == 'SNOWLIGHT'
    SetForceVehicleTrails(snow)
    SetForcePedFootstepsTracks(snow)
end

local function applyClock()
    if not state or not state.clock then return end
    local m = Shared.minutes(state.clock, now())
    local h = math.floor(m / 60)
    local mi = math.floor(m % 60)
    local s = math.floor((m * 60) % 60)
    NetworkOverrideClockTime(h, mi, s)
end

local function applyAll(instant)
    if not ready or paused or not state then return end
    applyClock()
    local w = wanted()
    if w and w ~= applied then setWeather(w, instant) end
    if Config.Blackout.enabled and state.blackout ~= appliedBlackout then
        appliedBlackout = state.blackout
        SetArtificialLightsState(state.blackout == true)
        SetArtificialLightsStateAffectsVehicles(false)
    end
end

-- One cheap loop: the clock every second, the region every 2 s.
CreateThread(function()
    local tick = 0
    while true do
        Wait(1000)
        if ready and not paused then
            tick = tick + 1
            if tick % 2 == 0 and Config.RegionsEnabled then
                local pos = GetEntityCoords(PlayerPedId())
                region = Shared.regionAt(pos, GetNameOfZone(pos.x, pos.y, pos.z))
            end
            applyAll(false)
        end
    end
end)

local function start()
    if ready then return end
    ready = true
    state = GlobalState.kd_weather or state
    applied = nil
    local pos = GetEntityCoords(PlayerPedId())
    region = Shared.regionAt(pos, GetNameOfZone(pos.x, pos.y, pos.z))
    applyAll(true)
end

-- wait until the player has spawned (character selection scripts set their own weather before that)
AddEventHandler('playerSpawned', start)
RegisterNetEvent('esx:playerLoaded', start)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', start)
RegisterNetEvent('qbx_core:client:playerLoaded', start)
AddEventHandler('onClientResourceStart', function(res)
    if res == GetCurrentResourceName() and NetworkIsPlayerActive(PlayerId()) and GetEntityModel(PlayerPedId()) ~= `player_zero` then
        start() -- resource restarted while playing
    end
end)

--- Other scripts can pause the sync (interiors, cutscenes, character selection).
local function setPaused(on)
    paused = on == true
    if not paused then
        applied, appliedBlackout = nil, nil
        applyAll(true)
    end
end
exports('SetPaused', setPaused)
-- local event only (not a net event, so the server or other players can't toggle it)
AddEventHandler('kd_weather:pause', function(on) setPaused(on) end)

exports('GetRegion', function() return region end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    SetArtificialLightsState(false)
    SetForceVehicleTrails(false)
    SetForcePedFootstepsTracks(false)
end)

---------------------------------------------------------------------
-- Menu
---------------------------------------------------------------------
local function set(data) TriggerServerEvent('kd_weather:set', data) end
local openMain

local function reopen(fn)
    Wait(200)
    fn()
end

local function clockText()
    if not state or not state.clock then return '--:--' end
    local m = Shared.minutes(state.clock, now())
    return ('%02d:%02d'):format(math.floor(m / 60), math.floor(m % 60))
end

local function openWeather(id)
    local all = id == 'all'
    local r = not all and state.regions[id]
    local reg = not all and Shared.regions[id]
    local options = {}
    if not all then
        options[1] = {
            title = r.locked and L('unlock_weather') or L('lock_weather'),
            description = r.locked and L('lock_on_desc') or L('lock_off_desc'),
            icon = r.locked and 'lock' or 'lock-open',
            iconColor = r.locked and '#f87171' or '#4ade80',
            onSelect = function()
                set({ region = id, locked = not r.locked })
                reopen(function() openWeather(id) end)
            end,
        }
    end
    for _, w in ipairs(Config.Weathers) do
        local cur = not all and w.id == r.weather
        options[#options + 1] = {
            title = Shared.weatherLabel(w.id),
            description = cur and L('current') or nil,
            icon = w.icon,
            iconColor = cur and '#4ade80' or nil,
            onSelect = function()
                set({ region = id, weather = w.id })
                reopen(openMain)
            end,
        }
    end
    lib.registerContext({
        id = 'kd_weather_region', menu = 'kd_weather_main', options = options,
        title = L('pick_weather', all and L('all_regions') or reg.label),
    })
    lib.showContext('kd_weather_region')
end

local function openTime()
    local options = {}
    for _, p in ipairs(Config.Presets) do
        options[#options + 1] = {
            title = L('preset_' .. p.key), description = ('%02d:%02d'):format(p.hour, p.minute), icon = 'clock',
            onSelect = function()
                set({ hour = p.hour, minute = p.minute })
                reopen(openMain)
            end,
        }
    end
    options[#options + 1] = {
        title = L('exact_time'), icon = 'keyboard',
        onSelect = function()
            local m = Shared.minutes(state.clock, now())
            local input = lib.inputDialog(L('pick_time'), {
                { type = 'number', label = L('hour'), default = math.floor(m / 60), min = 0, max = 23, required = true },
                { type = 'number', label = L('minute'), default = math.floor(m % 60), min = 0, max = 59 },
            })
            if input then set({ hour = input[1], minute = input[2] or 0 }) end
            reopen(openMain)
        end,
    }
    lib.registerContext({ id = 'kd_weather_time', title = L('pick_time'), menu = 'kd_weather_main', options = options })
    lib.showContext('kd_weather_time')
end

openMain = function()
    state = GlobalState.kd_weather or state
    if not state then return end
    local c = state.clock
    local options = {
        {
            title = L('time', clockText()),
            description = Config.Time.realTime and not c.locked and L('real_time') or L('time_desc'),
            icon = 'clock', arrow = true, onSelect = openTime,
        },
        {
            title = c.locked and L('time_locked') or L('time_running'),
            description = c.locked and L('time_run_desc') or L('time_lock_desc'),
            icon = c.locked and 'lock' or 'lock-open',
            iconColor = c.locked and '#f87171' or '#4ade80',
            onSelect = function()
                set({ timeLocked = not c.locked })
                reopen(openMain)
            end,
        },
    }
    local list = Config.RegionsEnabled and Config.Regions or { Config.Regions[1] }
    for _, r in ipairs(list) do
        local s = state.regions[r.id]
        local here = Config.RegionsEnabled and r.id == region
        options[#options + 1] = {
            title = ('%s%s · %s'):format(Config.RegionsEnabled and r.label or L('all_regions'), here and '  📍' or '', Shared.weatherLabel(s.weather)),
            description = L('region_desc', s.locked and ('🔒 ' .. L('locked')) or L('cycling')),
            icon = r.icon or 'cloud-sun',
            iconColor = s.locked and '#f87171' or nil,
            arrow = true,
            onSelect = function() openWeather(r.id) end,
        }
    end
    if Config.RegionsEnabled and #Config.Regions > 1 then
        options[#options + 1] = {
            title = L('all_regions'), description = L('all_desc'), icon = 'earth-europe', arrow = true,
            onSelect = function() openWeather('all') end,
        }
    end
    if Config.Blackout.enabled then
        options[#options + 1] = {
            title = state.blackout and L('blackout_on') or L('blackout_off'),
            description = L('blackout_desc'),
            icon = 'lightbulb',
            iconColor = state.blackout and '#f87171' or nil,
            onSelect = function()
                set({ blackout = not state.blackout })
                reopen(openMain)
            end,
        }
    end
    local here = Shared.regions[region]
    lib.registerContext({
        id = 'kd_weather_main', options = options,
        title = Config.RegionsEnabled and here and ('%s · %s'):format(L('title'), L('you_are_in', here.label)) or L('title'),
    })
    lib.showContext('kd_weather_main')
end

for _, cmd in ipairs(Config.Commands) do
    RegisterCommand(cmd, function()
        if not lib.callback.await('kd_weather:canUse', false) then
            return lib.notify({ type = 'error', title = L('title'), description = L('no_access') })
        end
        start()
        openMain()
    end, false)
    TriggerEvent('chat:addSuggestion', '/' .. cmd, L('suggestion'))
end
