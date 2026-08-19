local ox_inventory = exports.ox_inventory
local RESOURCE_STARTED_AT = os.time()

---Historial en memoria de lo que se hace desde la tablet. Se pierde al
---reiniciar el recurso: es para vigilar la sesion, no un log de auditoria.
local Log = {}

---@param src number
---@param category string
---@param message string
local function logAction(src, category, message)
    Log[#Log + 1] = {
        time = os.date('%H:%M:%S'),
        admin = GetPlayerName(src) or ('src ' .. tostring(src)),
        adminId = src,
        category = category,
        message = message,
    }

    if #Log > Config.logLimit then
        table.remove(Log, 1)
    end

    lib.print.info(('[dwk_tablet] %s | %s: %s'):format(GetPlayerName(src) or src, category, message))
end

---Comprueba ACE + optin. Notifica al jugador si no puede.
---@param src number
---@param action string clave de Config.perms
---@return boolean
local function allowed(src, action)
    local ace = Config.perms[action]
    if not ace then
        lib.print.warn(('accion sin permiso definido en Config.perms: %s'):format(action))
        return false
    end

    if not IsPlayerAceAllowed(src, ace) then
        exports.qbx_core:Notify(src, 'No tienes permisos para eso.', 'error')
        return false
    end

    if Config.requireOptIn and not exports.qbx_core:IsOptin(src) then
        exports.qbx_core:Notify(src, 'Usa /optin antes de administrar.', 'error')
        return false
    end

    return true
end

---@param src number
---@return table<string, boolean>
local function permMap(src)
    local map = {}
    for action, ace in pairs(Config.perms) do
        -- Coercion explicita a boolean real: en este servidor
        -- IsPlayerAceAllowed devuelve 1/nil en vez de true/false, y el
        -- cliente compara con "=== true", que falla contra un numero.
        map[action] = IsPlayerAceAllowed(src, ace) and true or false
    end
    return map
end

---@param id any
---@return number?
local function targetId(id)
    id = tonumber(id)
    if not id or not exports.qbx_core:GetPlayer(id) then return nil end
    return id
end

-- ---------------------------------------------------------------------------
-- Apertura y datos
-- ---------------------------------------------------------------------------

lib.callback.register('dwk_tablet:canOpen', function(src)
    if not IsPlayerAceAllowed(src, Config.perms.open) then
        exports.qbx_core:Notify(src, 'No tienes acceso a la tablet de administracion.', 'error')
        return false
    end

    if Config.requireOptIn and not exports.qbx_core:IsOptin(src) then
        exports.qbx_core:Notify(src, 'Usa /optin para activar el modo administrador.', 'error')
        return false
    end

    return {
        perms = permMap(src),
        aces = Config.perms, -- accion -> ACE exigido, para explicar que falta
        name = GetPlayerName(src),
        source = src,
    }
end)

lib.callback.register('dwk_tablet:getPlayers', function(src)
    if not allowed(src, 'open') then return {} end

    local list = {}
    for _, player in pairs(exports.qbx_core:GetQBPlayers()) do
        local data = player.PlayerData
        local id = data.source
        local ped = GetPlayerPed(id)
        local coords = GetEntityCoords(ped)

        list[#list + 1] = {
            id = id,
            name = GetPlayerName(id) or '?',
            citizenid = data.citizenid,
            firstname = data.charinfo and data.charinfo.firstname or '',
            lastname = data.charinfo and data.charinfo.lastname or '',
            job = data.job and data.job.label or '-',
            jobName = data.job and data.job.name,
            grade = data.job and data.job.grade and data.job.grade.name or '',
            onDuty = data.job and data.job.onduty or false,
            gang = data.gang and data.gang.name ~= 'none' and data.gang.label or nil,
            cash = data.money and data.money.cash or 0,
            bank = data.money and data.money.bank or 0,
            ping = GetPlayerPing(id),
            health = GetEntityHealth(ped),
            armour = GetPedArmour(ped),
            dead = data.metadata and (data.metadata.isdead or data.metadata.inlaststand) or false,
            bucket = GetPlayerRoutingBucket(id),
            coords = {
                x = qbx.math.round(coords.x, 1),
                y = qbx.math.round(coords.y, 1),
                z = qbx.math.round(coords.z, 1),
            },
            inVehicle = GetVehiclePedIsIn(ped, false) ~= 0,
        }
    end

    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end)

lib.callback.register('dwk_tablet:getServerInfo', function(src)
    if not allowed(src, 'open') then return {} end

    local time = GlobalState.currentTime
    local weather = GlobalState.weather

    return {
        players = #GetPlayers(),
        maxPlayers = GetConvarInt('sv_maxclients', 48),
        hostname = GetConvar('sv_hostname', 'FiveM'),
        uptime = math.floor(GetGameTimer() / 1000),
        realTime = os.date('%d/%m/%Y %H:%M:%S'),
        gameTime = time and ('%02d:%02d'):format(time.hour or 0, time.minute or 0) or nil,
        weather = weather and weather.weather or nil,
        blackout = GlobalState.blackOut or false,
        coreVersion = exports.qbx_core:GetCoreVersion(),
    }
end)

lib.callback.register('dwk_tablet:getIdentifiers', function(src, target)
    if not allowed(src, 'identifiers') then return end

    target = targetId(target)
    if not target then return end

    local ids = {}
    for _, idType in ipairs({ 'license', 'license2', 'steam', 'discord', 'fivem', 'ip' }) do
        local id = GetPlayerIdentifierByType(target, idType)
        if id then ids[#ids + 1] = { type = idType, value = id } end
    end
    return ids
end)

lib.callback.register('dwk_tablet:getGroups', function(src)
    if not allowed(src, 'open') then return {} end

    local jobs, gangs = {}, {}

    for name, data in pairs(exports.qbx_core:GetJobs()) do
        local grades = {}
        for grade, gradeData in pairs(data.grades) do
            grades[#grades + 1] = { grade = grade, name = gradeData.name }
        end
        table.sort(grades, function(a, b) return a.grade < b.grade end)
        jobs[#jobs + 1] = { name = name, label = data.label, grades = grades }
    end

    for name, data in pairs(exports.qbx_core:GetGangs()) do
        local grades = {}
        for grade, gradeData in pairs(data.grades) do
            grades[#grades + 1] = { grade = grade, name = gradeData.name }
        end
        table.sort(grades, function(a, b) return a.grade < b.grade end)
        gangs[#gangs + 1] = { name = name, label = data.label, grades = grades }
    end

    table.sort(jobs, function(a, b) return a.label < b.label end)
    table.sort(gangs, function(a, b) return a.label < b.label end)

    return { jobs = jobs, gangs = gangs }
end)

-- ---------------------------------------------------------------------------
-- Acciones sobre jugadores
-- ---------------------------------------------------------------------------

local playerActions = {}

playerActions['goto'] = function(src, target)
    local coords = GetEntityCoords(GetPlayerPed(target))
    TriggerClientEvent('dwk_tablet:client:teleport', src, { x = coords.x, y = coords.y, z = coords.z + 1.0 })
    return ('Te has teletransportado a %s.'):format(GetPlayerName(target))
end

playerActions.bring = function(src, target)
    local coords = GetEntityCoords(GetPlayerPed(src))
    TriggerClientEvent('dwk_tablet:client:teleport', target, { x = coords.x, y = coords.y, z = coords.z + 1.0 })
    return ('%s ha sido traido.'):format(GetPlayerName(target))
end

playerActions.spectate = function(src, target)
    TriggerClientEvent('dwk_tablet:client:spectate', src, target)
    return ('Espectando a %s.'):format(GetPlayerName(target))
end

playerActions.revive = function(_, target)
    exports.qbx_medical:Revive(target)
    return ('%s ha sido revivido.'):format(GetPlayerName(target))
end

playerActions.heal = function(_, target)
    local ped = GetPlayerPed(target)
    exports.qbx_medical:Heal(target)
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    return ('%s ha sido curado.'):format(GetPlayerName(target))
end

playerActions.armor = function(_, target, data)
    local amount = math.min(math.max(math.floor(tonumber(data and data.amount) or 100), 0), 100)
    local player = exports.qbx_core:GetPlayer(target)

    player.Functions.SetMetaData('armor', amount)
    SetPedArmour(GetPlayerPed(target), amount)

    return ('Chaleco de %s puesto a %d.'):format(GetPlayerName(target), amount)
end

playerActions.freeze = function(_, target, data)
    local state = data and data.state and true or false
    TriggerClientEvent('dwk_tablet:client:freeze', target, state)
    return ('%s %s.'):format(GetPlayerName(target), state and 'congelado' or 'descongelado')
end

playerActions.kill = function(_, target)
    SetEntityHealth(GetPlayerPed(target), 0)
    return ('%s ha sido eliminado.'):format(GetPlayerName(target))
end

playerActions.kick = function(src, target, data)
    local reason = type(data) == 'table' and type(data.reason) == 'string' and data.reason:sub(1, 200)
        or 'Expulsado por un administrador'

    lib.print.info(('[dwk_tablet] %s expulso a %s: %s'):format(GetPlayerName(src), GetPlayerName(target), reason))
    DropPlayer(target, ('Expulsado: %s'):format(reason))

    return 'Jugador expulsado.'
end

playerActions.ban = function(src, target, data)
    data = type(data) == 'table' and data or {}

    local reason = type(data.reason) == 'string' and data.reason:sub(1, 200) or 'Baneado por un administrador'
    local hours = tonumber(data.hours) or 0
    local permanent = hours <= 0
    local expire = permanent and 2145916800 or (os.time() + math.floor(hours * 3600))
    local name = GetPlayerName(target)

    MySQL.insert.await(
        'INSERT INTO bans (name, license, discord, ip, reason, expire, bannedby) VALUES (?, ?, ?, ?, ?, ?, ?)', {
            name,
            GetPlayerIdentifierByType(target, 'license'),
            GetPlayerIdentifierByType(target, 'discord'),
            GetPlayerIdentifierByType(target, 'ip'),
            reason,
            expire,
            GetPlayerName(src),
        })

    lib.print.info(('[dwk_tablet] %s baneo a %s (%s): %s')
        :format(GetPlayerName(src), name, permanent and 'permanente' or hours .. 'h', reason))

    DropPlayer(target, ('Baneado: %s\nExpira: %s'):format(reason, permanent and 'nunca' or os.date('%c', expire)))

    return ('%s baneado.'):format(name)
end

playerActions.bucket = function(_, target, data)
    local bucket = math.max(math.floor(tonumber(data and data.bucket) or 0), 0)
    exports.qbx_core:SetPlayerBucket(target, bucket)
    return ('%s movido al bucket %d.'):format(GetPlayerName(target), bucket)
end

playerActions.setMoney = function(_, target, data)
    data = type(data) == 'table' and data or {}

    local account = data.account == 'bank' and 'bank' or 'cash'
    local amount = math.floor(tonumber(data.amount) or 0)
    local player = exports.qbx_core:GetPlayer(target)

    if data.mode == 'set' then
        player.Functions.SetMoney(account, math.max(amount, 0), 'dwk_tablet')
    elseif amount < 0 then
        player.Functions.RemoveMoney(account, -amount, 'dwk_tablet')
    else
        player.Functions.AddMoney(account, amount, 'dwk_tablet')
    end

    return ('Dinero de %s actualizado (%s).'):format(GetPlayerName(target), account)
end

playerActions.setJob = function(_, target, data)
    data = type(data) == 'table' and data or {}

    local job = tostring(data.job or '')
    local grade = math.floor(tonumber(data.grade) or 0)
    if job == '' then return nil, 'Trabajo invalido.' end

    local player = exports.qbx_core:GetPlayer(target)
    if not player.Functions.SetJob(job, grade) then
        return nil, ('El trabajo "%s" no existe o el grado es invalido.'):format(job)
    end

    return ('%s ahora es %s (grado %d).'):format(GetPlayerName(target), job, grade)
end

playerActions.setGang = function(_, target, data)
    data = type(data) == 'table' and data or {}

    local gang = tostring(data.gang or '')
    local grade = math.floor(tonumber(data.grade) or 0)
    if gang == '' then return nil, 'Banda invalida.' end

    local player = exports.qbx_core:GetPlayer(target)
    if not player.Functions.SetGang(gang, grade) then
        return nil, ('La banda "%s" no existe o el grado es invalido.'):format(gang)
    end

    return ('Banda de %s actualizada a %s.'):format(GetPlayerName(target), gang)
end

playerActions.openInventory = function(src, target)
    ox_inventory:forceOpenInventory(src, 'player', target)
    return ('Abriendo inventario de %s.'):format(GetPlayerName(target))
end

playerActions.clearInventory = function(_, target)
    ox_inventory:ClearInventory(target)
    return ('Inventario de %s vaciado.'):format(GetPlayerName(target))
end

lib.callback.register('dwk_tablet:playerAction', function(src, action, target, data)
    local handler = playerActions[action]
    if not handler then return false, 'Accion desconocida.' end
    if not allowed(src, action) then return false end

    target = targetId(target)
    if not target then return false, 'Ese jugador ya no esta conectado.' end

    local ok, message, err = pcall(handler, src, target, data)
    if not ok then
        lib.print.error(('[dwk_tablet] fallo en playerAction "%s": %s'):format(action, message))
        return false, 'Error al ejecutar la accion.'
    end

    if err then return false, err end

    if message then logAction(src, 'jugador', message) end
    return true, message
end)

-- ---------------------------------------------------------------------------
-- Spawns: vehiculos, armas, municion e items
-- ---------------------------------------------------------------------------

lib.callback.register('dwk_tablet:spawnVehicle', function(src, model)
    if not allowed(src, 'spawnVehicle') then return false end
    if type(model) ~= 'string' or model == '' then return false, 'Modelo invalido.' end

    if not exports.qbx_core:GetVehiclesByName(model) then
        return false, ('El modelo "%s" no esta en qbx_core/shared/vehicles.lua.'):format(model)
    end

    local netId, vehicle = qbx.spawnVehicle({
        model = model,
        spawnSource = GetPlayerPed(src),
        warp = true,
    })

    if not netId then return false, 'No se pudo crear el vehiculo.' end

    if GetResourceState('qbx_vehiclekeys') == 'started' then
        exports.qbx_vehiclekeys:GiveKeys(src, vehicle)
    end

    return true, ('%s creado.'):format(model)
end)

---Entrega un item de ox_inventory validando que exista y que quepa
---@param src number quien ejecuta
---@param action string clave de Config.perms
---@param item string
---@param count number
---@param target number? destinatario, por defecto uno mismo
local function giveItem(src, action, item, count, target)
    if not allowed(src, action) then return false end
    if type(item) ~= 'string' then return false, 'Item invalido.' end

    local itemData = ox_inventory:Items(item)
    if not itemData then return false, ('El item "%s" no esta dado de alta.'):format(item) end

    count = math.floor(tonumber(count) or 1)
    if count < 1 then count = 1 end
    if count > 10000 then count = 10000 end

    local dest = target and targetId(target) or src
    if not dest then return false, 'Ese jugador ya no esta conectado.' end

    if not ox_inventory:CanCarryItem(dest, item, count) then
        return false, 'No puede cargar tanto peso.'
    end

    if not ox_inventory:AddItem(dest, item, count) then
        return false, 'ox_inventory rechazo el item (sin espacio?).'
    end

    logAction(src, 'items', ('%s x%d -> %s'):format(item, count, GetPlayerName(dest)))

    local label = itemData.label or item

    if dest == src then
        return true, ('Recibido: %s x%d.'):format(label, count)
    end

    lib.print.info(('[dwk_tablet] %s dio %s x%d a %s'):format(GetPlayerName(src), item, count, GetPlayerName(dest)))
    return true, ('Enviado %s x%d a %s.'):format(label, count, GetPlayerName(dest))
end

lib.callback.register('dwk_tablet:giveWeapon', function(src, item, target)
    return giveItem(src, 'giveWeapon', item, 1, target)
end)

lib.callback.register('dwk_tablet:giveAmmo', function(src, item, count, target)
    return giveItem(src, 'giveAmmo', item, count, target)
end)

lib.callback.register('dwk_tablet:giveItem', function(src, item, count, target)
    return giveItem(src, 'giveItem', item, count, target)
end)

-- ---------------------------------------------------------------------------
-- Servidor: anuncios, clima y hora
-- ---------------------------------------------------------------------------

lib.callback.register('dwk_tablet:announce', function(src, message)
    if not allowed(src, 'announce') then return false end
    if type(message) ~= 'string' or message:gsub('%s', '') == '' then return false, 'Mensaje vacio.' end

    message = message:sub(1, 300)

    TriggerClientEvent('chat:addMessage', -1, {
        color = { 255, 60, 60 },
        multiline = true,
        args = { 'ANUNCIO', message },
    })

    lib.print.info(('[dwk_tablet] anuncio de %s: %s'):format(GetPlayerName(src), message))
    return true, 'Anuncio enviado.'
end)

lib.callback.register('dwk_tablet:setWeather', function(src, weather)
    if not allowed(src, 'weather') then return false end

    local valid = false
    for _, entry in ipairs(Config.weathers) do
        if entry.id == weather then
            valid = true
            break
        end
    end

    if not valid then return false, 'Clima invalido.' end

    GlobalState.weather = { weather = weather, time = 9999999999 }
    return true, ('Clima cambiado a %s.'):format(weather)
end)

lib.callback.register('dwk_tablet:setTime', function(src, hour, minute)
    if not allowed(src, 'time') then return false end

    hour = math.floor(tonumber(hour) or 12) % 24
    minute = math.floor(tonumber(minute) or 0) % 60

    GlobalState.currentTime = { hour = hour, minute = minute }
    return true, ('Hora cambiada a %02d:%02d.'):format(hour, minute)
end)

lib.callback.register('dwk_tablet:toggleBlackout', function(src)
    if not allowed(src, 'weather') then return false end

    GlobalState.blackOut = not GlobalState.blackOut
    return true, ('Apagon %s.'):format(GlobalState.blackOut and 'activado' or 'desactivado')
end)

-- ---------------------------------------------------------------------------
-- Utilidades
-- ---------------------------------------------------------------------------

lib.callback.register('dwk_tablet:deleteVehicle', function(src, netId)
    if not allowed(src, 'spawnVehicle') then return false end

    local vehicle = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return false, 'Ese vehiculo ya no existe.'
    end

    exports.qbx_core:DeleteVehicle(vehicle)
    return true, 'Vehiculo eliminado.'
end)

lib.callback.register('dwk_tablet:getPlayerCoords', function(src, target)
    if not allowed(src, 'spectate') then return end

    target = targetId(target)
    if not target then return end

    local coords = GetEntityCoords(GetPlayerPed(target))
    return { x = coords.x, y = coords.y, z = coords.z }
end)

lib.callback.register('dwk_tablet:refuelVehicle', function(src, netId)
    if not allowed(src, 'spawnVehicle') then return false end

    local vehicle = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return false, 'Ese vehiculo ya no existe.'
    end

    -- ox_fuel guarda el combustible en un statebag replicado de la entidad
    Entity(vehicle).state:set('fuel', 100, true)
    return true, 'Deposito lleno.'
end)

-- ---------------------------------------------------------------------------
-- Recursos del servidor
-- ---------------------------------------------------------------------------

---@param name string
---@return boolean
local function isProtected(name)
    local lower = name:lower()
    for _, protected in ipairs(Config.protectedResources) do
        if protected:lower() == lower then return true end
    end
    return false
end

lib.callback.register('dwk_tablet:getResources', function(src)
    if not allowed(src, 'resources') then return {} end

    local list = {}

    for i = 0, GetNumResources() - 1 do
        local name = GetResourceByFindIndex(i)

        if name then
            list[#list + 1] = {
                name = name,
                state = GetResourceState(name),
                version = GetResourceMetadata(name, 'version', 0),
                author = GetResourceMetadata(name, 'author', 0),
                description = GetResourceMetadata(name, 'description', 0),
                protected = isProtected(name),
            }
        end
    end

    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end)

lib.callback.register('dwk_tablet:resourceAction', function(src, action, name)
    if not allowed(src, 'manageResources') then return false end

    -- 'refresh' no lleva nombre: relee la carpeta de recursos
    if action == 'refresh' then
        ExecuteCommand('refresh')
        lib.print.info(('[dwk_tablet] %s ejecuto refresh'):format(GetPlayerName(src)))
        return true, 'Lista de recursos actualizada.'
    end

    if type(name) ~= 'string' or name == '' then return false, 'Recurso invalido.' end
    if GetResourceState(name) == 'missing' then return false, ('El recurso "%s" no existe.'):format(name) end

    if isProtected(name) and action ~= 'start' then
        return false, ('"%s" esta protegido en Config.protectedResources.'):format(name)
    end

    local ok

    if action == 'start' then
        if GetResourceState(name) == 'started' then return false, ('"%s" ya esta iniciado.'):format(name) end
        ok = StartResource(name)
    elseif action == 'stop' then
        if GetResourceState(name) ~= 'started' then return false, ('"%s" no esta iniciado.'):format(name) end
        ok = StopResource(name)
    elseif action == 'restart' then
        ExecuteCommand(('restart %s'):format(name))
        ok = true
    else
        return false, 'Accion de recurso desconocida.'
    end

    if not ok then return false, ('No se pudo %s "%s".'):format(action, name) end

    lib.print.info(('[dwk_tablet] %s ejecuto %s sobre %s'):format(GetPlayerName(src), action, name))

    local labels = { start = 'iniciado', stop = 'detenido', restart = 'reiniciado' }
    return true, ('"%s" %s.'):format(name, labels[action])
end)

-- ---------------------------------------------------------------------------
-- Apariencia: menu de illenium y cambio de ped
-- ---------------------------------------------------------------------------

lib.callback.register('dwk_tablet:openPedMenu', function(src, target)
    if not allowed(src, 'pedMenu') then return false end

    if GetResourceState('illenium-appearance') ~= 'started' then
        return false, 'illenium-appearance no esta iniciado.'
    end

    -- nil = a uno mismo
    local dest = target and targetId(target) or src
    if not dest then return false, 'Ese jugador ya no esta conectado.' end

    -- Mismo evento que usa el comando /pedmenu de illenium. El "true" abre el
    -- menu en modo ped: sin cobrar y con todos los modelos disponibles.
    TriggerClientEvent('illenium-appearance:client:openClothingShopMenu', dest, true)

    if dest == src then return true, 'Abriendo el menu de apariencia.' end
    return true, ('Menu de apariencia abierto a %s.'):format(GetPlayerName(dest))
end)

lib.callback.register('dwk_tablet:setPed', function(src, model, target)
    if not allowed(src, 'setPed') then return false end
    if type(model) ~= 'string' or model:gsub('%s', '') == '' then return false, 'Modelo invalido.' end

    model = model:lower():gsub('[^%w_]', '')
    if model == '' then return false, 'Modelo invalido.' end

    local dest = target and targetId(target) or src
    if not dest then return false, 'Ese jugador ya no esta conectado.' end

    -- La comprobacion de que el modelo existe solo puede hacerla el cliente
    -- (IsModelInCdimage), asi que la respuesta final llega desde alli.
    TriggerClientEvent('dwk_tablet:client:setPed', dest, model)

    lib.print.info(('[dwk_tablet] %s cambio el ped de %s a %s')
        :format(GetPlayerName(src), GetPlayerName(dest), model))

    if dest == src then return true, ('Aplicando el ped %s...'):format(model) end
    return true, ('Ped %s aplicado a %s.'):format(model, GetPlayerName(dest))
end)

-- ---------------------------------------------------------------------------
-- Robos: recursos de la carpeta [robos]
-- ---------------------------------------------------------------------------

lib.callback.register('dwk_tablet:getRobberyResources', function(src)
    if not allowed(src, 'robberies') then return {} end

    local list = {}

    for i = 0, GetNumResources() - 1 do
        local name = GetResourceByFindIndex(i)

        -- GetResourcePath revela en que categoria vive el recurso, asi no hay
        -- que mantener una lista de nombres a mano.
        if name then
            local path = GetResourcePath(name) or ''

            if path:find(Config.robberyFolder, 1, true) then
                list[#list + 1] = {
                    name = name,
                    state = GetResourceState(name),
                    version = GetResourceMetadata(name, 'version', 0),
                    description = GetResourceMetadata(name, 'description', 0),
                    protected = false,
                }
            end
        end
    end

    table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
    return list
end)

-- ---------------------------------------------------------------------------
-- Economia
-- ---------------------------------------------------------------------------

lib.callback.register('dwk_tablet:getEconomy', function(src)
    if not allowed(src, 'economy') then return {} end

    local list, totalCash, totalBank = {}, 0, 0

    for _, player in pairs(exports.qbx_core:GetQBPlayers()) do
        local data = player.PlayerData
        local cash = data.money and data.money.cash or 0
        local bank = data.money and data.money.bank or 0

        totalCash += cash
        totalBank += bank

        list[#list + 1] = {
            id = data.source,
            name = GetPlayerName(data.source) or '?',
            character = ('%s %s'):format(data.charinfo and data.charinfo.firstname or '',
                data.charinfo and data.charinfo.lastname or ''),
            citizenid = data.citizenid,
            job = data.job and data.job.label or '-',
            cash = cash,
            bank = bank,
            total = cash + bank,
        }
    end

    table.sort(list, function(a, b) return a.total > b.total end)

    return {
        players = list,
        totalCash = totalCash,
        totalBank = totalBank,
        total = totalCash + totalBank,
        average = #list > 0 and math.floor((totalCash + totalBank) / #list) or 0,
    }
end)

lib.callback.register('dwk_tablet:economyAction', function(src, target, data)
    if not allowed(src, 'editEconomy') then return false end

    data = type(data) == 'table' and data or {}
    target = targetId(target)
    if not target then return false, 'Ese jugador ya no esta conectado.' end

    local account = data.account == 'bank' and 'bank' or 'cash'
    local amount = math.floor(tonumber(data.amount) or 0)
    local mode = data.mode

    if amount == 0 and mode ~= 'set' then return false, 'Cantidad invalida.' end

    local player = exports.qbx_core:GetPlayer(target)
    local name = GetPlayerName(target)
    local message

    if mode == 'set' then
        player.Functions.SetMoney(account, math.max(amount, 0), 'dwk_tablet')
        message = ('%s de %s fijado en %s'):format(account, name, amount)
    elseif mode == 'remove' then
        if not player.Functions.RemoveMoney(account, math.abs(amount), 'dwk_tablet') then
            return false, 'No tiene suficiente dinero.'
        end
        message = ('quitados %s de %s a %s'):format(math.abs(amount), account, name)
    else
        player.Functions.AddMoney(account, math.abs(amount), 'dwk_tablet')
        message = ('dados %s de %s a %s'):format(math.abs(amount), account, name)
    end

    logAction(src, 'economia', message)
    return true, message
end)

-- ---------------------------------------------------------------------------
-- Cuentas de sociedad (Renewed-Banking)
-- ---------------------------------------------------------------------------

---@return boolean
local function bankingReady()
    return GetResourceState('Renewed-Banking') == 'started'
end

lib.callback.register('dwk_tablet:getSocieties', function(src)
    if not allowed(src, 'societies') then return {} end
    if not bankingReady() then return { available = false } end

    local accounts = {}

    -- Las cuentas de sociedad de Renewed-Banking se llaman igual que el job
    for name, job in pairs(exports.qbx_core:GetJobs()) do
        local ok, money = pcall(function()
            return exports['Renewed-Banking']:getAccountMoney(name)
        end)

        if ok and money then
            accounts[#accounts + 1] = { name = name, label = job.label, money = money }
        end
    end

    table.sort(accounts, function(a, b) return a.money > b.money end)
    return { available = true, accounts = accounts }
end)

lib.callback.register('dwk_tablet:societyAction', function(src, account, data)
    if not allowed(src, 'editSocieties') then return false end
    if not bankingReady() then return false, 'Renewed-Banking no esta iniciado.' end

    data = type(data) == 'table' and data or {}
    if type(account) ~= 'string' or account == '' then return false, 'Cuenta invalida.' end

    local amount = math.abs(math.floor(tonumber(data.amount) or 0))
    if amount == 0 then return false, 'Cantidad invalida.' end

    local reason = ('dwk_tablet (%s)'):format(GetPlayerName(src))
    local ok

    if data.mode == 'remove' then
        ok = pcall(function()
            exports['Renewed-Banking']:removeAccountMoney(account, amount, reason)
        end)
    else
        ok = pcall(function()
            exports['Renewed-Banking']:addAccountMoney(account, amount, reason)
        end)
    end

    if not ok then return false, 'Renewed-Banking rechazo la operacion.' end

    local message = ('%s %s a la cuenta %s'):format(
        data.mode == 'remove' and 'quitados' or 'anadidos', amount, account)

    logAction(src, 'sociedad', message)
    return true, message
end)

-- ---------------------------------------------------------------------------
-- Permisos: grupos ACE con persistencia propia
-- ---------------------------------------------------------------------------

local ADMINS_FILE = 'data/admins.json'

---Admins guardados por la tablet: { { identifier = 'license:...', group = 'admin', name = '...' } }
local StoredAdmins = {}

local function loadStoredAdmins()
    local raw = LoadResourceFile(cache.resource, ADMINS_FILE)
    if not raw or raw == '' then return end

    local ok, decoded = pcall(json.decode, raw)
    if ok and type(decoded) == 'table' then StoredAdmins = decoded end
end

local function saveStoredAdmins()
    SaveResourceFile(cache.resource, ADMINS_FILE, json.encode(StoredAdmins, { indent = true }), -1)
end

---Reaplica los grupos guardados. Los ACE de FXServer no persisten entre
---arranques, asi que sin esto los admins dados desde la tablet se perderian.
local function applyStoredAdmins()
    for _, entry in ipairs(StoredAdmins) do
        if entry.identifier and entry.group then
            lib.addPrincipal(('identifier.%s'):format(entry.identifier), ('group.%s'):format(entry.group))
        end
    end

    if #StoredAdmins > 0 then
        lib.print.info(('[dwk_tablet] reaplicados %d permisos guardados'):format(#StoredAdmins))
    end
end

CreateThread(function()
    loadStoredAdmins()
    Wait(1000) -- deja que los ACE del server.cfg se registren primero
    applyStoredAdmins()
end)

---@param src number
---@return string? license del jugador, la usamos como identificador estable
local function licenseOf(src)
    local license = GetPlayerIdentifierByType(src, 'license')
    return license
end

lib.callback.register('dwk_tablet:getPermissions', function(src)
    if not allowed(src, 'permissions') then return {} end

    local players = {}

    for _, player in pairs(exports.qbx_core:GetQBPlayers()) do
        local id = player.PlayerData.source
        local groups = {}

        for _, group in ipairs(Config.aceGroups) do
            if IsPlayerAceAllowed(id, group.name) then groups[#groups + 1] = group.name end
        end

        players[#players + 1] = {
            id = id,
            name = GetPlayerName(id) or '?',
            citizenid = player.PlayerData.citizenid,
            license = licenseOf(id),
            groups = groups,
            isWildcard = IsPlayerAceAllowed(id, ('__probe_%d'):format(math.random(100000, 999999))),
        }
    end

    table.sort(players, function(a, b) return a.id < b.id end)

    return {
        players = players,
        stored = StoredAdmins,
        groups = Config.aceGroups,
    }
end)

lib.callback.register('dwk_tablet:permissionAction', function(src, action, data)
    if not allowed(src, 'editPermissions') then return false end

    data = type(data) == 'table' and data or {}

    local group = tostring(data.group or '')
    local valid = false
    for _, entry in ipairs(Config.aceGroups) do
        if entry.name == group then valid = true break end
    end

    if action ~= 'forget' and not valid then return false, 'Grupo invalido.' end

    -- quitar una entrada guardada sin tocar al jugador conectado
    if action == 'forget' then
        local identifier = tostring(data.identifier or '')
        local removed

        for i = #StoredAdmins, 1, -1 do
            if StoredAdmins[i].identifier == identifier then
                removed = StoredAdmins[i]
                table.remove(StoredAdmins, i)
            end
        end

        if not removed then return false, 'Esa entrada ya no existe.' end

        saveStoredAdmins()
        lib.removePrincipal(('identifier.%s'):format(identifier), ('group.%s'):format(removed.group))

        local message = ('olvidado %s (%s)'):format(removed.name or identifier, removed.group)
        logAction(src, 'permisos', message)
        return true, message
    end

    local target = targetId(data.target)
    if not target then return false, 'Ese jugador ya no esta conectado.' end
    if target == src then return false, 'No puedes cambiarte los permisos a ti mismo.' end

    local license = licenseOf(target)
    if not license then return false, 'Ese jugador no tiene license.' end

    local name = GetPlayerName(target)
    local message

    if action == 'grant' then
        lib.addPrincipal(('player.%d'):format(target), ('group.%s'):format(group))
        lib.addPrincipal(('identifier.%s'):format(license), ('group.%s'):format(group))

        -- se guarda para reaplicarlo en el siguiente arranque
        local exists
        for _, entry in ipairs(StoredAdmins) do
            if entry.identifier == license and entry.group == group then exists = true break end
        end

        if not exists then
            StoredAdmins[#StoredAdmins + 1] = {
                identifier = license,
                group = group,
                name = name,
                citizenid = exports.qbx_core:GetPlayer(target).PlayerData.citizenid,
                grantedBy = GetPlayerName(src),
                grantedAt = os.date('%d/%m/%Y %H:%M'),
            }
            saveStoredAdmins()
        end

        message = ('%s ahora es %s'):format(name, group)
    elseif action == 'revoke' then
        lib.removePrincipal(('player.%d'):format(target), ('group.%s'):format(group))
        lib.removePrincipal(('identifier.%s'):format(license), ('group.%s'):format(group))

        for i = #StoredAdmins, 1, -1 do
            if StoredAdmins[i].identifier == license and StoredAdmins[i].group == group then
                table.remove(StoredAdmins, i)
            end
        end
        saveStoredAdmins()

        message = ('%s ya no es %s'):format(name, group)
    else
        return false, 'Accion de permisos desconocida.'
    end

    TriggerClientEvent('QBCore:Client:OnPermissionUpdate', target)
    logAction(src, 'permisos', message)
    return true, message
end)

-- ---------------------------------------------------------------------------
-- Acciones masivas y limpieza del mundo
-- ---------------------------------------------------------------------------

lib.callback.register('dwk_tablet:massAction', function(src, action)
    if not allowed(src, 'massActions') then return false end

    local players = exports.qbx_core:GetQBPlayers()
    local count = 0

    if action == 'reviveAll' then
        for _, player in pairs(players) do
            exports.qbx_medical:Revive(player.PlayerData.source)
            count += 1
        end
    elseif action == 'healAll' then
        for _, player in pairs(players) do
            local id = player.PlayerData.source
            exports.qbx_medical:Heal(id)
            SetEntityHealth(GetPlayerPed(id), GetEntityMaxHealth(GetPlayerPed(id)))
            count += 1
        end
    elseif action == 'bringAll' then
        local coords = GetEntityCoords(GetPlayerPed(src))
        for _, player in pairs(players) do
            local id = player.PlayerData.source
            if id ~= src then
                TriggerClientEvent('dwk_tablet:client:teleport', id,
                    { x = coords.x, y = coords.y, z = coords.z + 1.0 })
                count += 1
            end
        end
    elseif action == 'unfreezeAll' then
        for _, player in pairs(players) do
            TriggerClientEvent('dwk_tablet:client:freeze', player.PlayerData.source, false)
            count += 1
        end
    else
        return false, 'Accion masiva desconocida.'
    end

    local message = ('%s aplicado a %d jugador(es)'):format(action, count)
    logAction(src, 'masivo', message)
    return true, message
end)

lib.callback.register('dwk_tablet:worldCleanup', function(src, action)
    if not allowed(src, 'worldCleanup') then return false end

    if action == 'emptyVehicles' then
        local removed = 0

        for _, vehicle in ipairs(GetAllVehicles()) do
            local occupied = false

            for seat = -1, 8 do
                if GetPedInVehicleSeat(vehicle, seat) ~= 0 then
                    occupied = true
                    break
                end
            end

            if not occupied then
                exports.qbx_core:DeleteVehicle(vehicle)
                removed += 1
            end
        end

        local message = ('%d vehiculos vacios eliminados'):format(removed)
        logAction(src, 'limpieza', message)
        return true, message
    end

    if action == 'strayPeds' then
        local removed = 0

        for _, ped in ipairs(GetAllPeds()) do
            if not IsPedAPlayer(ped) and GetPedType(ped) ~= 28 then
                DeleteEntity(ped)
                removed += 1
            end
        end

        local message = ('%d peds eliminados'):format(removed)
        logAction(src, 'limpieza', message)
        return true, message
    end

    return false, 'Accion de limpieza desconocida.'
end)

-- ---------------------------------------------------------------------------
-- Historial
-- ---------------------------------------------------------------------------

lib.callback.register('dwk_tablet:getLogs', function(src)
    if not allowed(src, 'logs') then return {} end

    local reversed = {}
    for i = #Log, 1, -1 do
        reversed[#reversed + 1] = Log[i]
    end
    return reversed
end)

-- ---------------------------------------------------------------------------
-- Diagnostico temporal de permisos: /tabletdebug
-- Util cuando un ACE deberia estar concedido y la tablet lo sigue bloqueando.
-- Quitar este bloque una vez resuelto.
-- ---------------------------------------------------------------------------

RegisterCommand('tabletdebug', function(source)
    if source == 0 then return end -- solo desde el juego

    if not IsPlayerAceAllowed(source, Config.perms.open) then
        TriggerClientEvent('chat:addMessage', source, { args = { '^1dwk_tablet', 'No tienes ni el permiso para abrir la tablet (' .. Config.perms.open .. ').' } })
        return
    end

    local checks = {
        'mod', 'admin', 'god',
        'spawnVehicle', 'giveWeapon', 'giveAmmo',
        ('__dwk_probe_%d__'):format(math.random(1000, 9999)), -- string que nadie deberia haber concedido nunca
    }

    local lines = { '--- dwk_tablet debug: ' .. GetPlayerName(source) .. ' ---' }

    -- Si esto no cambia tras un restart, el recurso NO se ha recargado de verdad.
    lines[#lines + 1] = ('Config.perms en memoria ahora mismo: spawnVehicle=%s giveWeapon=%s giveAmmo=%s'):format(
        tostring(Config.perms.spawnVehicle), tostring(Config.perms.giveWeapon), tostring(Config.perms.giveAmmo))
    lines[#lines + 1] = ('Este codigo del servidor arranco hace %d segundos'):format(os.time() - RESOURCE_STARTED_AT)

    lines[#lines + 1] = 'Identificadores que ve el servidor:'
    for _, id in ipairs(GetPlayerIdentifiers(source)) do
        lines[#lines + 1] = ('  %s'):format(id)
    end

    lines[#lines + 1] = 'IsPlayerAceAllowed:'
    for _, ace in ipairs(checks) do
        lines[#lines + 1] = ('  %-24s -> %s'):format(ace, IsPlayerAceAllowed(source, ace) and 'SI' or 'NO')
    end

    -- Esto es EXACTAMENTE lo que dwk_tablet:canOpen le manda al cliente.
    -- Si aqui sale bien pero en la tablet sale mal, el fallo esta en el
    -- viaje servidor->cliente->NUI, no en el calculo del permiso.
    local map = permMap(source)
    lines[#lines + 1] = 'permMap(source) -- esto es lo que recibe el cliente:'
    for _, action in ipairs({ 'open', 'spawnVehicle', 'giveWeapon', 'giveAmmo' }) do
        lines[#lines + 1] = ('  %-24s -> %s (tipo lua: %s)'):format(action, tostring(map[action]), type(map[action]))
    end

    for _, line in ipairs(lines) do
        print(('[dwk_tablet debug] %s'):format(line))
        TriggerClientEvent('chat:addMessage', source, { args = { '^3dwk_tablet', line } })
    end
end, false)
