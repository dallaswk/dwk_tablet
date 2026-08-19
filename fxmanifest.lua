fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'dwk_tablet'
author 'dwkadmin'
description 'Tablet de administracion para Qbox (qbx_core + ox_inventory + ox_lib)'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    '@qbx_core/modules/lib.lua',
    'config/shared.lua',
}

client_scripts {
    'client/actions.lua',
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

ui_page 'web/index.html'

files {
    'data/*.lua',
    'web/index.html',
    'web/css/app.css',
    'web/js/app.js',
    'web/img/vehicles/*.png',
    'web/img/peds/*.png',
    'web/img/vehicles/*.jpg',
    'web/img/vehicles/*.webp',
}

dependencies {
    'ox_lib',
    'qbx_core',
    'ox_inventory',
}
