fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'z-storage'
description 'Storage Box Rental System for Patoche Map'
author 'ZoniBoy00'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/config.lua',
    'shared/units.lua'
}

client_scripts {
    'client/menu.lua',
    'client/main.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua'
}

dependencies {
    'qbx_core',
    'ox_lib',
    'ox_target',
    'ox_inventory',
    'oxmysql'
}
