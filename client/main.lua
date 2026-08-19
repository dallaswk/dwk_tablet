local isOpen = false
local perms = {}
local catalog
local refreshThread = 0

local ANIM_DICT = 'amb@code_human_in_bus_passenger_idles@female@tablet@base'
local ANIM_NAME = 'base'
local PROP_MODEL = `prop_cs_tablet`
local tabletProp

-- ---------------------------------------------------------------------------
-- Catalogo: se construye una sola vez por sesion
-- ---------------------------------------------------------------------------

---@param name string
---@param item table
---@return string
local function imageFor(name, item)
    if item.client and item.client.image then return item.client.image end
    return ('nui://ox_inventory/web/images/%s.png'):format(name)
end

---Lee todos los items dados de alta en ox_inventory y los separa por tipo.
local function buildCatalog()
    local items, weapons, ammo, components = {}, {}, {}, {}

    for name, item in pairs(exports.ox_inventory:Items()) do
        local entry = {
            name = name,
            label = item.label or name,
            weight = item.weight or 0,
            image = imageFor(name, item),
            description = item.description,
            stack = item.stack ~= false,
            close = item.close ~= false,
            degrade = item.degrade,
        }

        if item.weapon then
            entry.ammoname = item.ammoname
            entry.durability = item.durability
            entry.throwable = item.throwable or false
            entry.melee = not item.ammoname and not item.throwable
            weapons[#weapons + 1] = entry
        elseif item.ammo then
            ammo[#ammo + 1] = entry
        elseif item.component then
            entry.type = item.type
            components[#components + 1] = entry
        else
            entry.consume = item.consume
            items[#items + 1] = entry
        end
    end

    local function byLabel(a, b) return a.label:lower() < b.label:lower() end
    table.sort(items, byLabel)
    table.sort(weapons, byLabel)
    table.sort(ammo, byLabel)
    table.sort(components, byLabel)

    -- Vehiculos agrupados como los define qbx_core/shared/vehicles.lua
    local byCategory = exports.qbx_core:GetVehiclesByCategory()
    local categories = {}

    for _, category in ipairs(Config.vehicleCategories) do
        local list = byCategory[category.id]
        if list then
            local vehicles = {}
            for _, vehicle in ipairs(list) do
                vehicles[#vehicles + 1] = {
                    model = vehicle.model,
                    name = vehicle.name,
                    brand = vehicle.brand ~= '' and vehicle.brand or nil,
                    price = vehicle.price,
                    type = vehicle.type,
                }
            end
            table.sort(vehicles, function(a, b) return a.name:lower() < b.name:lower() end)

            categories[#categories + 1] = {
                id = category.id,
                label = category.label,
                icon = category.icon,
                count = #vehicles,
                vehicles = vehicles,
            }
        end
    end

    -- Peds agrupados como los define Config.peds
    local pedGroups, pedOrder = {}, {}
    for _, ped in ipairs(Config.peds) do
        local group = ped.group or 'Otros'

        if not pedGroups[group] then
            pedGroups[group] = { id = group, label = group, peds = {} }
            pedOrder[#pedOrder + 1] = pedGroups[group]
        end

        local list = pedGroups[group].peds
        list[#list + 1] = {
            model = ped.model,
            label = ped.label or ped.model,
            custom = ped.custom or false,
            image = ('img/peds/%s.png'):format(ped.model),
        }
    end

    for _, group in ipairs(pedOrder) do
        group.count = #group.peds
    end

    return {
        items = items,
        weapons = weapons,
        ammo = ammo,
        components = components,
        vehicleCategories = categories,
        pedGroups = pedOrder,
        teleports = Config.teleports,
        mlos = Config.mlos,
        weathers = Config.weathers,
        times = Config.times,
        ammoAmounts = Config.ammoAmounts,
        itemAmounts = Config.itemAmounts,
    }
end

-- ---------------------------------------------------------------------------
-- Animacion de tablet
-- ---------------------------------------------------------------------------

local function startAnimation()
    if not Config.useAnimation then return end

    lib.requestAnimDict(ANIM_DICT)
    lib.requestModel(PROP_MODEL)

    TaskPlayAnim(cache.ped, ANIM_DICT, ANIM_NAME, 3.0, 3.0, -1, 49, 0, false, false, false)

    if not tabletProp or not DoesEntityExist(tabletProp) then
        local coords = GetEntityCoords(cache.ped)
        tabletProp = CreateObject(PROP_MODEL, coords.x, coords.y, coords.z, true, true, false)
        AttachEntityToEntity(tabletProp, cache.ped, GetPedBoneIndex(cache.ped, 60309),
            0.0, 0.0, 0.03, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    end

    SetModelAsNoLongerNeeded(PROP_MODEL)
end

local function stopAnimation()
    if tabletProp and DoesEntityExist(tabletProp) then
        DeleteEntity(tabletProp)
    end
    tabletProp = nil

    if Config.useAnimation then
        StopAnimTask(cache.ped, ANIM_DICT, ANIM_NAME, 1.0)
        ClearPedTasks(cache.ped)
    end
end

-- ---------------------------------------------------------------------------
-- Abrir / cerrar
-- ---------------------------------------------------------------------------

local function pushPlayers()
    SendNUIMessage({
        action = 'players',
        players = lib.callback.await('dwk_tablet:getPlayers', false),
    })
end

local function pushServerInfo()
    SendNUIMessage({
        action = 'serverInfo',
        info = lib.callback.await('dwk_tablet:getServerInfo', false),
    })
end

local function closeTablet()
    if not isOpen then return end

    isOpen = false
    refreshThread += 1

    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
    stopAnimation()
end

local function openTablet()
    if isOpen then return closeTablet() end

    local access = lib.callback.await('dwk_tablet:canOpen', false)
    if not access then return end

    perms = access.perms
    catalog = catalog or buildCatalog()

    isOpen = true
    startAnimation()

    SendNUIMessage({
        action = 'open',
        perms = perms,
        aces = access.aces,
        self = {
            name = access.name,
            source = access.source,
        },
        state = Actions.getState(),
        catalog = catalog,
        groups = lib.callback.await('dwk_tablet:getGroups', false),
    })

    SetNuiFocus(true, true)

    pushPlayers()
    pushServerInfo()

    -- Refresco periodico mientras este abierta
    refreshThread += 1
    local thread = refreshThread
    CreateThread(function()
        while isOpen and thread == refreshThread do
            Wait(Config.playerRefresh)
            if isOpen and thread == refreshThread then
                pushPlayers()
                pushServerInfo()
            end
        end
    end)
end

RegisterCommand(Config.command, function()
    openTablet()
end, false)

RegisterKeyMapping(Config.command, 'Abrir la tablet de administracion', 'keyboard', Config.defaultKey)

-- ---------------------------------------------------------------------------
-- Callbacks de la interfaz
-- ---------------------------------------------------------------------------

---@param name string
---@param fn function
local function nui(name, fn)
    RegisterNUICallback(name, function(data, cb)
        local ok, result = pcall(fn, data or {})
        if not ok then
            lib.print.error(('[dwk_tablet] fallo en el callback "%s": %s'):format(name, result))
            cb({ ok = false, message = 'Error interno, mira la consola F8.' })
            return
        end
        cb(result or { ok = true })
    end)
end

nui('close', function()
    closeTablet()
    return { ok = true }
end)

nui('refresh', function()
    pushPlayers()
    pushServerInfo()
    return { ok = true }
end)

nui('playerAction', function(data)
    local ok, message = lib.callback.await('dwk_tablet:playerAction', false, data.action, data.target, data.data)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    pushPlayers()
    return { ok = ok, message = message }
end)

nui('spawnVehicle', function(data)
    local ok, message = lib.callback.await('dwk_tablet:spawnVehicle', false, data.model)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('giveWeapon', function(data)
    local ok, message = lib.callback.await('dwk_tablet:giveWeapon', false, data.item, data.target)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('giveAmmo', function(data)
    local ok, message = lib.callback.await('dwk_tablet:giveAmmo', false, data.item, data.count, data.target)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('giveItem', function(data)
    local ok, message = lib.callback.await('dwk_tablet:giveItem', false, data.item, data.count, data.target)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('serverAction', function(data)
    local ok, message

    if data.action == 'announce' then
        ok, message = lib.callback.await('dwk_tablet:announce', false, data.message)
    elseif data.action == 'weather' then
        ok, message = lib.callback.await('dwk_tablet:setWeather', false, data.weather)
    elseif data.action == 'time' then
        ok, message = lib.callback.await('dwk_tablet:setTime', false, data.hour, data.minute)
    elseif data.action == 'blackout' then
        ok, message = lib.callback.await('dwk_tablet:toggleBlackout', false)
    else
        return { ok = false, message = 'Accion de servidor desconocida.' }
    end

    if message then Actions.notify(message, ok and 'success' or 'error') end
    pushServerInfo()
    return { ok = ok, message = message }
end)

nui('getIdentifiers', function(data)
    local ids = lib.callback.await('dwk_tablet:getIdentifiers', false, data.target)
    return { ok = ids ~= nil, identifiers = ids }
end)

nui('getResources', function()
    return { ok = true, resources = lib.callback.await('dwk_tablet:getResources', false) }
end)

nui('resourceAction', function(data)
    local ok, message = lib.callback.await('dwk_tablet:resourceAction', false, data.action, data.name)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('openPedMenu', function(data)
    -- El menu de illenium es otra NUI: hay que cerrar la tablet antes o las dos
    -- se pelean por el foco del raton.
    closeTablet()

    local ok, message = lib.callback.await('dwk_tablet:openPedMenu', false, data.target)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('setPed', function(data)
    local ok, message = lib.callback.await('dwk_tablet:setPed', false, data.model, data.target)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('getRobberyResources', function()
    return { ok = true, resources = lib.callback.await('dwk_tablet:getRobberyResources', false) }
end)

-- El panel de BMX y sus datos son callbacks del propio dwk_bmx_robbery: se
-- llaman directamente para reutilizar SU validacion de admin en vez de
-- duplicarla aqui.
local BMX = 'dwk_bmx_robbery'

---@return boolean
local function bmxReady()
    if GetResourceState(BMX) ~= 'started' then
        Actions.notify('dwk_bmx_robbery no esta iniciado.', 'error')
        return false
    end
    return true
end

nui('bmxData', function()
    if not bmxReady() then return { ok = false } end

    return {
        ok = true,
        stats = lib.callback.await('dwk_bmx_robbery:admin:getStats', false),
        jobs = lib.callback.await('dwk_bmx_robbery:admin:getJobs', false),
    }
end)

nui('bmxPanel', function()
    if not bmxReady() then return { ok = false } end

    closeTablet()
    ExecuteCommand('bmxrobbery')
    return { ok = true }
end)

nui('bmxTool', function(data)
    if not bmxReady() then return { ok = false } end

    local ok, result = lib.callback.await('dwk_bmx_robbery:admin:tool', false, data.action, data.data)

    -- 'jobCoords' devuelve coords en vez de mensaje: se usa para el teleport
    if data.action == 'jobCoords' then
        if ok and type(result) == 'table' then
            closeTablet()
            Actions.teleport(result)
            Actions.notify('Teletransportado al encargo.', 'success')
            return { ok = true }
        end
        Actions.notify('Ese encargo no tiene una bici localizable ahora mismo.', 'error')
        return { ok = false }
    end

    local message = type(result) == 'string' and result
        or (type(result) == 'number' and ('%d afectados.'):format(result))
        or (ok and 'Hecho.' or 'No se pudo completar.')

    Actions.notify(message, ok and 'success' or 'error')
    return { ok = ok, message = message }
end)

nui('getEconomy', function()
    return { ok = true, economy = lib.callback.await('dwk_tablet:getEconomy', false) }
end)

nui('economyAction', function(data)
    local ok, message = lib.callback.await('dwk_tablet:economyAction', false, data.target, data.data)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('getSocieties', function()
    return { ok = true, societies = lib.callback.await('dwk_tablet:getSocieties', false) }
end)

nui('societyAction', function(data)
    local ok, message = lib.callback.await('dwk_tablet:societyAction', false, data.account, data.data)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('getPermissions', function()
    return { ok = true, permissions = lib.callback.await('dwk_tablet:getPermissions', false) }
end)

nui('permissionAction', function(data)
    local ok, message = lib.callback.await('dwk_tablet:permissionAction', false, data.action, data.data)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('massAction', function(data)
    local ok, message = lib.callback.await('dwk_tablet:massAction', false, data.action)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('worldCleanup', function(data)
    local ok, message = lib.callback.await('dwk_tablet:worldCleanup', false, data.action)
    if message then Actions.notify(message, ok and 'success' or 'error') end
    return { ok = ok, message = message }
end)

nui('getLogs', function()
    return { ok = true, logs = lib.callback.await('dwk_tablet:getLogs', false) }
end)

nui('copy', function(data)
    if type(data.text) ~= 'string' then return { ok = false } end
    lib.setClipboard(data.text)
    Actions.notify('Copiado al portapapeles.', 'success')
    return { ok = true }
end)

-- Acciones locales. Las que sacan al admin de la interfaz la cierran primero.
local selfActions = {
    noclip = function()
        closeTablet()
        return Actions.toggleNoclip(), 'noclip'
    end,
    godmode = function() return Actions.toggleGodmode(), 'godmode' end,
    invisible = function() return Actions.toggleInvisible(), 'invisible' end,
    names = function() return Actions.toggleNames(), 'names' end,
    waypoint = function()
        closeTablet()
        Actions.teleportToWaypoint()
    end,
    clearWeapons = function() Actions.clearWeapons() end,
    repairVehicle = function() Actions.repairVehicle() end,
    cleanVehicle = function() Actions.cleanVehicle() end,
    tuneVehicle = function() Actions.maxTuneVehicle() end,
    deleteVehicle = function() Actions.deleteVehicle() end,
    refuelVehicle = function() Actions.refuelVehicle() end,
    flipVehicle = function() Actions.flipVehicle() end,
    stopSpectate = function() return Actions.stopSpectate(), 'spectating' end,
    copyCoords = function()
        local coords = Actions.copyCoords()
        lib.setClipboard(coords)
        Actions.notify(('Coordenadas copiadas: %s'):format(coords), 'success')
    end,
}

nui('selfAction', function(data)
    local handler = selfActions[data.action]
    if not handler then return { ok = false, message = 'Accion desconocida.' } end

    local state, toggle = handler()
    return { ok = true, state = state, toggle = toggle }
end)

nui('teleport', function(data)
    if type(data.coords) ~= 'table' then return { ok = false } end

    closeTablet()
    Actions.teleport(data.coords)
    Actions.notify(('Teletransportado a %s.'):format(data.label or 'las coordenadas'), 'success')
    return { ok = true }
end)

nui('spectate', function(data)
    closeTablet()
    local ok = lib.callback.await('dwk_tablet:playerAction', false, 'spectate', data.target)
    return { ok = ok }
end)

-- ---------------------------------------------------------------------------
-- Eventos del servidor
-- ---------------------------------------------------------------------------

RegisterNetEvent('dwk_tablet:client:teleport', function(coords)
    if type(coords) ~= 'table' then return end
    Actions.teleport(coords)
end)

RegisterNetEvent('dwk_tablet:client:freeze', function(state)
    FreezeEntityPosition(cache.ped, state and true or false)
    Actions.notify(state and 'Has sido congelado por un administrador.' or 'Ya puedes moverte.',
        state and 'error' or 'success')
end)

RegisterNetEvent('dwk_tablet:client:spectate', function(target)
    Actions.spectate(target)
end)

RegisterNetEvent('dwk_tablet:client:setPed', function(model)
    if type(model) ~= 'string' then return end

    local hash = joaat(model)
    if not IsModelInCdimage(hash) then
        Actions.notify(('El modelo "%s" no existe o no esta cargado en el servidor.'):format(model), 'error')
        return
    end

    -- illenium-appearance mantiene su propio estado del ped: si usamos su
    -- export en vez de SetPlayerModel a pelo, la ropa y el skin guardado no se
    -- corrompen.
    if GetResourceState('illenium-appearance') == 'started' then
        exports['illenium-appearance']:setPlayerModel(model)
    else
        lib.requestModel(hash)
        SetPlayerModel(cache.playerId, hash)
        SetModelAsNoLongerNeeded(hash)
    end

    Actions.notify(('Ahora eres %s.'):format(model), 'success')
end)

-- ---------------------------------------------------------------------------
-- Limpieza
-- ---------------------------------------------------------------------------

AddEventHandler('onResourceStop', function(resource)
    if resource ~= cache.resource then return end

    if isOpen then SetNuiFocus(false, false) end
    if tabletProp and DoesEntityExist(tabletProp) then DeleteEntity(tabletProp) end

    Actions.stopSpectate()
    SetEntityVisible(cache.ped, true, false)
    SetEntityCollision(cache.ped, true, true)
    FreezeEntityPosition(cache.ped, false)
    SetEntityInvincible(cache.ped, false)
    SetPlayerInvincible(cache.playerId, false)
end)
