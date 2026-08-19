Config = {}

-- Comando y tecla para abrir la tablet
Config.command = 'tablet'
Config.defaultKey = 'F10'

-- Exigir /optin igual que qbx_adminmenu (qbx_core config.server.requireOptIn)
Config.requireOptIn = true

-- Refresco de la lista de jugadores mientras la tablet esta abierta (ms)
Config.playerRefresh = 5000

-- Animacion de tablet en la mano al abrir
Config.useAnimation = true

-- ACE necesario por accion. Grupos de Qbox: 'god' > 'admin' > 'mod'
Config.perms = {
    open            = 'mod',

    -- Jugadores
    ['goto']        = 'mod', -- 'goto' es palabra reservada en Lua: hace falta la notacion con corchetes
    bring           = 'mod',
    spectate        = 'mod',
    revive          = 'mod',
    heal            = 'mod',
    armor           = 'mod',
    freeze          = 'mod',
    kill            = 'admin',
    kick            = 'mod',
    ban             = 'admin',
    bucket          = 'admin',
    setMoney        = 'admin',
    setJob          = 'admin',
    setGang         = 'admin',
    openInventory   = 'admin',
    clearInventory  = 'god',
    identifiers     = 'admin',

    -- Spawns: vuelto a 'admin', confirmado con /tabletdebug que tu cuenta
    -- ya lo tiene (SI) sin depender de los ACE granulares nuevos, que se
    -- han quedado a medio aplicar en el server.cfg. Si en el futuro
    -- consigues confirmar con /tabletdebug que spawnVehicle/giveWeapon/
    -- giveAmmo dan SI de verdad, puedes volver a poner esos nombres aqui.
    spawnVehicle    = 'admin',
    giveWeapon      = 'admin',
    giveAmmo        = 'admin',
    giveItem        = 'admin',

    -- Servidor
    announce        = 'admin',
    weather         = 'admin',
    time            = 'admin',

    -- Recursos y apariencia
    resources       = 'admin', -- ver la lista de recursos
    manageResources = 'admin', -- start / stop / restart / refresh
    pedMenu         = 'admin', -- abrir el menu de illenium a alguien
    setPed          = 'admin', -- cambiar el modelo de ped de alguien
    robberies       = 'admin', -- gestionar los robos de [robos]

    -- Economia
    economy         = 'admin', -- ver el dinero de los jugadores
    editEconomy     = 'admin', -- modificarlo
    societies       = 'admin', -- cuentas de negocio/sociedad
    editSocieties   = 'admin',

    -- Permisos
    permissions     = 'admin', -- ver quien es admin
    editPermissions = 'admin', -- dar y quitar grupos. Bajado de 'god' a peticion del dueno del servidor: cualquier admin puede conceder y revocar grupos, incluido quitarte el tuyo

    -- Extras
    massActions     = 'admin', -- acciones sobre todos los jugadores a la vez
    worldCleanup    = 'admin', -- limpiar vehiculos, props y peds
    logs            = 'admin', -- historial de acciones de la tablet
}

-- Grupos ACE que la app de Permisos puede conceder y quitar.
-- El orden es de menor a mayor: solo se muestran como escalera informativa.
Config.aceGroups = {
    { name = 'mod',   label = 'Moderador', description = 'Acciones basicas sobre jugadores' },
    { name = 'admin', label = 'Admin',     description = 'Spawns, sanciones, mundo y recursos' },
    { name = 'god',   label = 'God',       description = 'Todo, incluida la gestion de permisos' },
}

-- Cuantas acciones guarda el historial en memoria (se pierde al reiniciar)
Config.logLimit = 300

-- Carpeta (categoria de recursos) donde viven los robos
Config.robberyFolder = '[robos]'

-- Recursos que la tablet nunca deja parar ni reiniciar: si se caen, se cae el
-- servidor entero (o la propia tablet, y perderias el control desde el juego).
Config.protectedResources = {
    'dwk_tablet',
    'ox_lib',
    'oxmysql',
    'qbx_core',
    'ox_inventory',
    'spawnmanager',
    'sessionmanager',
    'mapmanager',
    'chat',
    'baseevents',
    'hardcap',
    'monitor',
}

-- Categorias de vehiculos de qbx_core/shared/vehicles.lua traducidas y ordenadas
Config.vehicleCategories = {
    { id = 'super',          label = 'Super deportivos', icon = 'flame' },
    { id = 'sports',         label = 'Deportivos',       icon = 'zap' },
    { id = 'sportsclassics', label = 'Clasicos',         icon = 'star' },
    { id = 'muscle',         label = 'Muscle',           icon = 'gauge' },
    { id = 'coupes',         label = 'Coupes',           icon = 'car' },
    { id = 'sedans',         label = 'Berlinas',         icon = 'car' },
    { id = 'compacts',       label = 'Compactos',        icon = 'car' },
    { id = 'suvs',           label = 'SUV',              icon = 'truck' },
    { id = 'offroad',        label = 'Todoterreno',      icon = 'mountain' },
    { id = 'motorcycles',    label = 'Motos',            icon = 'bike' },
    { id = 'cycles',         label = 'Bicicletas',       icon = 'bike' },
    { id = 'vans',           label = 'Furgonetas',       icon = 'truck' },
    { id = 'commercial',     label = 'Comerciales',      icon = 'truck' },
    { id = 'industrial',     label = 'Industriales',     icon = 'wrench' },
    { id = 'utility',        label = 'Utilitarios',      icon = 'wrench' },
    { id = 'service',        label = 'Servicios',        icon = 'bus' },
    { id = 'emergency',      label = 'Emergencias',      icon = 'siren' },
    { id = 'military',       label = 'Militares',        icon = 'shield' },
    { id = 'planes',         label = 'Aviones',          icon = 'plane' },
    { id = 'helicopters',    label = 'Helicopteros',     icon = 'heli' },
    { id = 'boats',          label = 'Barcos',           icon = 'boat' },
    { id = 'trains',         label = 'Trenes',           icon = 'train' },
    { id = 'openwheel',      label = 'Formula',          icon = 'flag' },
}

-- Cantidades rapidas
Config.ammoAmounts = { 30, 60, 120, 250 }
Config.itemAmounts = { 1, 5, 10, 50 }

-- Destinos de teletransporte rapido
Config.teleports = {
    { label = 'Legion Square',      coords = { x = 215.9, y = -810.0, z = 30.7 } },
    { label = 'Comisaria Mission Row', coords = { x = 441.7, y = -982.0, z = 30.7 } },
    { label = 'Hospital Pillbox',   coords = { x = 298.6, y = -584.7, z = 43.3 } },
    { label = 'Aeropuerto LSIA',    coords = { x = -1037.0, y = -2737.6, z = 20.2 } },
    { label = 'Puerto de Elysian',  coords = { x = 112.6, y = -2984.9, z = 6.0 } },
    { label = 'Sandy Shores',       coords = { x = 1853.2, y = 3689.4, z = 34.3 } },
    { label = 'Paleto Bay',         coords = { x = -448.4, y = 6013.1, z = 31.7 } },
    { label = 'Monte Chiliad',      coords = { x = 501.5, y = 5604.5, z = 797.9 } },
    { label = 'Prision Bolingbroke',coords = { x = 1845.0, y = 2585.9, z = 45.7 } },
    { label = 'Casino Diamond',     coords = { x = 925.3, y = 46.1, z = 81.1 } },
    { label = 'Cayo Perico',        coords = { x = 4840.6, y = -5174.5, z = 2.4 } },
}

-- Presets de clima. Valores aceptados por Renewed-Weathersync (client/admin.lua)
Config.weathers = {
    { id = 'EXTRASUNNY', label = 'Soleado' },
    { id = 'CLEAR',      label = 'Despejado' },
    { id = 'CLEARING',   label = 'Despejando' },
    { id = 'CLOUDS',     label = 'Nubes' },
    { id = 'OVERCAST',   label = 'Cubierto' },
    { id = 'RAIN',       label = 'Lluvia' },
    { id = 'THUNDER',    label = 'Tormenta' },
    { id = 'SMOG',       label = 'Smog' },
    { id = 'FOGGY',      label = 'Niebla' },
    { id = 'SNOW',       label = 'Nieve' },
    { id = 'SNOWLIGHT',  label = 'Nieve ligera' },
    { id = 'BLIZZARD',   label = 'Ventisca' },
    { id = 'XMAS',       label = 'Navidad' },
    { id = 'NEUTRAL',    label = 'Neutro' },
}

-- Horas rapidas
Config.times = {
    { label = 'Amanecer', hour = 6 },
    { label = 'Manana',   hour = 9 },
    { label = 'Mediodia', hour = 12 },
    { label = 'Tarde',    hour = 18 },
    { label = 'Noche',    hour = 23 },
    { label = 'Madrugada',hour = 3 },
}

-- Lista de peds: se genera a partir de
-- wiki.rage.mp/wiki/Peds (752 modelos con miniatura en web/img/peds).
-- Los peds propios del servidor se marcan con custom = true en data/peds.lua
Config.peds = require 'data.peds'

-- Interiores y MLO instalados en tu servidor. Vacio por defecto: cada
-- servidor tiene los suyos. Ver el README para el formato y para saber
-- como sacar las coordenadas desde la propia tablet.
Config.mlos = {}
