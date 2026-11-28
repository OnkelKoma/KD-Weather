fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'kd_weather'
author 'Koma Development · komadev.dk'
description 'KD-Weather - synced time and weather with its own weather for Los Santos, Sandy Shores and Paleto Bay'
version '1.0.0'
repository 'https://github.com/OnkelKoma/KD-Weather'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'locales/*.lua',
    'shared/shared.lua',
}

client_script 'client/main.lua'
server_script 'server/main.lua'

dependency 'ox_lib'
