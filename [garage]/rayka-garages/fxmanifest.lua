fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'rayka-garages nopixel v'
author 'Rayka'
description 'Rayka Devleopment https://discord.gg/bZhPTNcj2'
version '1.0.0'

ui_page 'web/build/index.html'

files {
    'web/build/index.html',
    'web/build/**/*',
}

data_file 'DLC_ITYP_REQUEST' 'stream/pd_garage_kiosk.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/parking_kiosk.ytyp'

shared_scripts {
    '@ox_lib/init.lua',
    '@lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
    'client/vehicle.lua',
    'client/kiosk.lua',
    'client/parking.lua',
    'client/editor.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/database.lua',
    'server/vehicles.lua',
    'server/main.lua',
    'server/admin.lua',
}

dependencies {
    'oxmysql',
    'ox_lib',
    'lib',
}
