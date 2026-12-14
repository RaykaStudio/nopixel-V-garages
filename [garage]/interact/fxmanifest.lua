fx_version 'cerulean'
game 'gta5'
use_experimental_fxv2_oal 'yes'
lua54 'yes'

name 'Rayka interact'
author 'rayka'
description 'Rayka Devleopment https://discord.gg/bZhPTNcj2'
version '1.0'

files {
    'client/api.lua',
    'client/helpers.lua',
    'client/glyphs.lua',
    'config/settings.lua',
    'config/logger.lua',
    'ui/hud/*.png'
}

shared_scripts {
    '@ox_lib/init.lua',
    '@lib/init.lua',
}

client_scripts {
    'client/sprites.lua',
    'client/renderer.lua'
}

dependencies {
    'ox_lib',
    'lib'
}
