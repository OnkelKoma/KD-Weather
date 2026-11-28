--[[
    KD-Weather · Koma Development · komadev.dk
    Free and open source (MIT, see LICENSE).

    Time and weather that are the same for every player. Los Santos, Sandy Shores and Paleto Bay
    each have their own weather, and each can be locked on its own.
]]

Config = {}

-- 'da' or 'en' (files in locales/)
Config.Locale = 'da'

-- Commands that open the menu
Config.Commands = { 'weather', 'time' }

---------------------------------------------------------------------
-- Who may change time and weather
---------------------------------------------------------------------
-- Any one of these is enough. The server always checks, the menu only hides itself.
Config.Access = {
    everyone = false,                       -- true = every player (fine on a test server)
    ace      = 'kd_weather.admin',          -- add_ace group.admin kd_weather.admin allow
    groups   = { 'admin', 'superadmin', 'god' }, -- ESX group / QBCore permission / Qbox ace group.<name>
    discord  = {                            -- Discord user ids (right click a user > Copy User ID)
        -- '123456789012345678',
    },
}

---------------------------------------------------------------------
-- Time
---------------------------------------------------------------------
Config.Time = {
    hour             = 12,     -- time when the server starts
    minute           = 0,
    locked           = false,  -- start with the clock frozen
    secondsPerMinute = 2,      -- real seconds per in-game minute (GTA default 2 = a day in 48 min)
    realTime         = false,  -- true = follow the server's real clock instead
}

---------------------------------------------------------------------
-- Regions
---------------------------------------------------------------------
-- Each region has its own weather. A player is in the first region whose `zones` list holds
-- the zone they stand in (GetNameOfZone), otherwise the region whose y-band they are in.
-- Set Config.RegionsEnabled = false for one weather everywhere (the first region is used).
Config.RegionsEnabled = true

Config.Regions = {
    {
        id = 'lossantos', label = 'Los Santos', icon = 'city',
        maxY = 1300.0,
        weather = 'CLEAR',
        -- weathers the automatic cycle may pick here
        cycle = { 'EXTRASUNNY', 'CLEAR', 'CLOUDS', 'OVERCAST', 'SMOG', 'FOGGY', 'CLEARING', 'RAIN', 'THUNDER' },
        zones = {},
    },
    {
        id = 'sandy', label = 'Sandy Shores', icon = 'sun-plant-wilt',
        minY = 1300.0, maxY = 5200.0,
        weather = 'EXTRASUNNY',
        -- the desert: hardly any rain
        cycle = { 'EXTRASUNNY', 'CLEAR', 'CLOUDS', 'SMOG', 'CLEARING', 'OVERCAST' },
        zones = {},
    },
    {
        id = 'paleto', label = 'Paleto Bay', icon = 'tree',
        minY = 5200.0,
        weather = 'CLOUDS',
        -- up north by the coast: more clouds, fog and rain
        cycle = { 'CLEAR', 'CLOUDS', 'OVERCAST', 'FOGGY', 'CLEARING', 'RAIN', 'THUNDER' },
        zones = { 'PALETO', 'PROCOB' },
    },
}

---------------------------------------------------------------------
-- Weather
---------------------------------------------------------------------
Config.Weather = {
    cycleMinutes = { 15, 30 },  -- real minutes between automatic changes (random in this range), per region
    transition   = 15,          -- seconds a change takes to blend in
    persist      = true,        -- remember time, weather and locks across server restarts
}

-- Which weather can follow which (the cycle never jumps from sun straight into a thunderstorm)
Config.Transitions = {
    EXTRASUNNY = { 'EXTRASUNNY', 'CLEAR', 'CLOUDS' },
    CLEAR      = { 'EXTRASUNNY', 'CLEAR', 'CLOUDS', 'SMOG', 'FOGGY' },
    CLOUDS     = { 'CLEAR', 'CLOUDS', 'OVERCAST', 'CLEARING', 'SMOG' },
    OVERCAST   = { 'CLOUDS', 'OVERCAST', 'RAIN', 'CLEARING' },
    RAIN       = { 'RAIN', 'THUNDER', 'CLEARING', 'OVERCAST' },
    THUNDER    = { 'RAIN', 'CLEARING' },
    CLEARING   = { 'CLEAR', 'CLOUDS', 'EXTRASUNNY' },
    SMOG       = { 'CLEAR', 'CLOUDS', 'FOGGY' },
    FOGGY      = { 'CLEAR', 'SMOG', 'CLOUDS', 'OVERCAST' },
}

-- Weathers in the menu (labels in locales/)
Config.Weathers = {
    { id = 'EXTRASUNNY', icon = 'sun' },
    { id = 'CLEAR',      icon = 'sun' },
    { id = 'CLOUDS',     icon = 'cloud' },
    { id = 'OVERCAST',   icon = 'cloud' },
    { id = 'SMOG',       icon = 'smog' },
    { id = 'FOGGY',      icon = 'smog' },
    { id = 'CLEARING',   icon = 'cloud-sun' },
    { id = 'RAIN',       icon = 'cloud-rain' },
    { id = 'THUNDER',    icon = 'cloud-bolt' },
    { id = 'SNOWLIGHT',  icon = 'snowflake' },
    { id = 'SNOW',       icon = 'snowflake' },
    { id = 'BLIZZARD',   icon = 'snowflake' },
    { id = 'XMAS',       icon = 'tree' },
    { id = 'HALLOWEEN',  icon = 'ghost' },
}

-- Quick times in the menu
Config.Presets = {
    { key = 'morning', hour = 7,  minute = 0 },
    { key = 'noon',    hour = 12, minute = 0 },
    { key = 'evening', hour = 19, minute = 0 },
    { key = 'night',   hour = 0,  minute = 0 },
}

-- Blackout: city lights off (vehicle lights stay on). Can be toggled in the menu.
Config.Blackout = { enabled = true, start = false }
