<div align="center">

# 🌦️ KD-Weather

**Synced time and weather for FiveM, with different weather in Los Santos, Sandy Shores and Paleto Bay.**

It can rain in the city while the desert is dry. Every player sees the same sky, the weather blends in smoothly when you drive between regions, and staff can change or lock each region from a simple menu.

![FiveM](https://img.shields.io/badge/FiveM-cerulean-f40552?style=flat-square)
![Lua](https://img.shields.io/badge/Lua-5.4-2C2D72?style=flat-square&logo=lua)
![ox_lib](https://img.shields.io/badge/ox__lib-required-1e1e1e?style=flat-square)
![QBox](https://img.shields.io/badge/QBox-supported-6c5ce7?style=flat-square)
![QBCore](https://img.shields.io/badge/QBCore-supported-d63031?style=flat-square)
![ESX](https://img.shields.io/badge/ESX-supported-0984e3?style=flat-square)
![Standalone](https://img.shields.io/badge/Standalone-supported-2d3436?style=flat-square)
![License](https://img.shields.io/badge/license-MIT-green?style=flat-square)

</div>

---

## ✨ Features

- **Weather per region.** Los Santos, Sandy Shores and Paleto Bay each have their own weather and their own lock. Add, remove or resize regions in the config.
- **Smooth changes.** Driving from the city to the desert blends the weather over 15 seconds (configurable).
- **The same for every player.** The server owns everything. The clock is shared as a timestamp, so nothing is sent every few seconds and every client still shows the same minute.
- **A realistic cycle.** Each region changes by itself every 15-30 minutes, and only to weathers that make sense next (sun never turns straight into a thunderstorm). The desert barely gets rain, while the north gets more fog and rain.
- **Lock what you want.** Freeze the time, lock one region's weather, or set one weather for all regions at once.
- **Blackout.** Turn the city lights off for events and heists. Vehicle lights stay on.
- **Real time** mode that follows the server's clock (optional).
- **Remembers everything** (time, weather, locks, blackout) across restarts.
- **Flexible access:** everyone, an ace, ESX/QBCore/Qbox admin groups, or specific Discord user ids.
- **Works with character selection.** The sync waits until the player has spawned, and other scripts can pause it with an export (interiors, cutscenes).
- **Exports** for other scripts, console commands and an optional Discord log of every change.
- **Locales:** English and Danish included.

---

## 📦 Requirements

| Resource | |
|---|---|
| [ox_lib](https://github.com/overextended/ox_lib) | required |
| ESX / QBCore / Qbox | optional (only used for admin groups) |

Turn off any other weather or time script (`vSync`, `qb-weathersync`, `cd_easytime` ...), otherwise they fight each other.

---

## 🔧 Installation

1. Download the latest release and put the folder in your resources as `kd_weather`.
2. Add it to `server.cfg` after `ox_lib`:
   ```cfg
   ensure ox_lib
   ensure kd_weather
   ```
3. Give staff access in `server.cfg` (or use groups / Discord ids in `config.lua`):
   ```cfg
   add_ace group.admin kd_weather.admin allow
   ```
4. *(optional)* Discord log of every change:
   ```cfg
   set kd_weather_webhook "https://discord.com/api/webhooks/..."
   ```

---

## 🎮 Usage

`/weather` or `/time` opens the menu:

- **Time:** quick presets (morning, noon, evening, night) or an exact time, and freeze or run the clock.
- **Each region:** the current weather and whether it is locked. Open it to pick a weather or toggle the lock. 📍 marks the region you are in.
- **All regions:** one weather everywhere.
- **Blackout** on/off.

### Console

```
kdweather <lossantos|sandy|paleto|all> <WEATHER>   e.g. kdweather sandy CLEAR
kdtime <hour> [minute]                             e.g. kdtime 21 30
kdtime freeze | kdtime run
```

---

## ⚙️ Configuration

Everything is in [`config.lua`](config.lua), and all text is in [`locales/`](locales).

| Option | What it does |
|---|---|
| `Config.Access` | `everyone`, an `ace`, framework `groups`, and `discord` user ids. Any one of them gives access |
| `Config.Time` | Start time, start frozen, seconds per game minute, or `realTime` |
| `Config.RegionsEnabled` | `false` = one weather for the whole map |
| `Config.Regions` | Name, start weather, the weathers its cycle may pick, and where it is: a y-band (`minY` / `maxY`) and/or GTA zone names (`zones`, see `GetNameOfZone`) |
| `Config.Weather` | Minutes between automatic changes, blend time, remember across restarts |
| `Config.Transitions` | Which weather may follow which |
| `Config.Weathers` | The weathers in the menu |
| `Config.Blackout` | Allow blackout, and whether it starts on |

---

## 🧩 For developers

```lua
-- server
exports.kd_weather:SetWeather('sandy', 'RAIN')   -- region id or 'all'
exports.kd_weather:LockWeather('paleto', true)
exports.kd_weather:SetTime(22, 0)
exports.kd_weather:FreezeTime(true)
exports.kd_weather:SetBlackout(true)
exports.kd_weather:GetWeather('lossantos')       -- 'CLEAR'
exports.kd_weather:GetTime()                     -- hour, minute

-- client
exports.kd_weather:SetPaused(true)   -- stop syncing (interiors, cutscenes); false syncs again at once
exports.kd_weather:GetRegion()       -- 'lossantos' | 'sandy' | 'paleto'
TriggerEvent('kd_weather:pause', true)
```

The full state is in `GlobalState.kd_weather` (`clock`, `regions`, `blackout`).

---

## 📜 Changelog

**1.0.0**
- First public release (it was kd_time on my own server): weather per region, a realistic cycle, synced clock, blackout, persistence, access by ace / group / Discord id.

---

## 📄 License

[MIT](LICENSE). Free to use, change and share. A link back is appreciated.

<div align="center">

Made by **Koma Development** · [komadev.dk](https://komadev.dk)

</div>
