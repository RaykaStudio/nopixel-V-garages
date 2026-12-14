fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'lib'
description 'Rayka Devleopment https://discord.gg/bZhPTNcj2'
version '2.0.0'

dependencies {
    'oxmysql'
}

files {
    'init.lua',
    'bridge/shared.lua',
    'bridge/client.lua',
    'bridge/target.lua',
    'bridge/sound.lua',
    'web/uisound.js'
}

shared_script 'config.lua'

client_scripts {
    'client/sound.lua',
    'client/idlecam.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/inventory.lua'
}
