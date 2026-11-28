-- Shared helpers: locale, region lookup and the clock (same maths on server and client)
Locales = Locales or {}

function L(key, ...)
    local lang = Locales[Config.Locale] or Locales.en or {}
    local s = lang[key] or (Locales.en and Locales.en[key]) or key
    if select('#', ...) > 0 then
        local ok, out = pcall(string.format, s, ...)
        if ok then return out end
    end
    return s
end

Shared = { regions = {}, valid = {} }

for _, w in ipairs(Config.Weathers) do Shared.valid[w.id] = true end

for i, r in ipairs(Config.Regions) do
    r.index = i
    r.zoneSet = {}
    for _, z in ipairs(r.zones or {}) do r.zoneSet[z:upper()] = true end
    Shared.regions[r.id] = r
end

function Shared.weatherLabel(id) return L('w_' .. tostring(id)) end

--- Region id at a position. zoneName = GetNameOfZone (client only, optional).
function Shared.regionAt(pos, zoneName)
    local list = Config.Regions
    if not Config.RegionsEnabled then return list[1].id end
    if zoneName then
        zoneName = zoneName:upper()
        for _, r in ipairs(list) do
            if r.zoneSet[zoneName] then return r.id end
        end
    end
    for _, r in ipairs(list) do
        if (not r.minY or pos.y >= r.minY) and (not r.maxY or pos.y < r.maxY) then return r.id end
    end
    return list[1].id
end

--- Minutes since midnight (float) for a clock state at unix time `now`.
--- clock = { base = minutes at `ts`, ts = unix seconds, locked = bool, rate = seconds per game minute }
--- (Real-time mode is just rate = 60 with base taken from the server's clock.)
function Shared.minutes(clock, now)
    if not clock then return 720 end
    local m = clock.base
    if not clock.locked then m = m + (now - clock.ts) / clock.rate end
    return m % 1440
end
