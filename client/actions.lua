--- Acciones que se ejecutan enteras en el cliente del administrador.
--- El servidor nunca confia en esto: aqui solo hay cosas locales (noclip,
--- camara, teletransportes propios y tuneo del vehiculo que ocupa).

Actions = {}

local noclip = false
local godmode = false
local invisible = false
local showNames = false
local spectating = false
local spectateTarget

local NOCLIP_SPEEDS = { 0.5, 1.5, 5.0, 15.0 }
local noclipSpeed = 2

---@param message string
---@param type? 'inform'|'error'|'success'|'warning'
local function notify(message, type)
    lib.notify({ title = 'Tablet', description = message, type = type or 'inform' })
end

Actions.notify = notify

-- ---------------------------------------------------------------------------
-- Teletransporte
-- ---------------------------------------------------------------------------

---Teletransporta al jugador local buscando suelo firme.
---@param coords vector3|{x: number, y: number, z: number}
function Actions.teleport(coords)
    local x, y, z = coords.x + 0.0, coords.y + 0.0, coords.z + 0.0
    local ped = cache.ped
    local vehicle = GetVehiclePedIsIn(ped, false)
    local entity = vehicle ~= 0 and vehicle or ped

    DoScreenFadeOut(250)
    while not IsScreenFadedOut() do Wait(0) end

    -- Fuerza la carga del colisionador antes de soltar al jugador
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoordsNoOffset(entity, x, y, z, false, false, false)

    local attempts = 0
    while not HasCollisionLoadedAroundEntity(entity) and attempts < 100 do
        RequestCollisionAtCoord(x, y, z)
        attempts += 1
        Wait(10)
    end

    local found, groundZ = GetGroundZFor_3dCoord(x, y, z + 1.0, false)
    if found and math.abs(groundZ - z) < 50.0 then
        SetEntityCoordsNoOffset(entity, x, y, groundZ + 1.0, false, false, false)
    end

    if vehicle ~= 0 then SetVehicleOnGroundProperly(vehicle) end

    DoScreenFadeIn(250)
end

---Teletransporta al marcador del mapa (tpm)
function Actions.teleportToWaypoint()
    local blip = GetFirstBlipInfoId(8) -- waypoint
    if not DoesBlipExist(blip) then
        notify('No tienes ningun marcador en el mapa.', 'error')
        return
    end

    local coords = GetBlipInfoIdCoord(blip)

    -- El marcador no trae altura: se prueban alturas de abajo a arriba
    for z = 0, 1000, 25 do
        local found, groundZ = GetGroundZFor_3dCoord(coords.x, coords.y, z + 0.0, false)
        if found then
            Actions.teleport({ x = coords.x, y = coords.y, z = groundZ })
            notify('Teletransportado al marcador.', 'success')
            return
        end
        RequestCollisionAtCoord(coords.x, coords.y, z + 0.0)
        Wait(0)
    end

    Actions.teleport({ x = coords.x, y = coords.y, z = 500.0 })
    notify('Marcador sin suelo detectable: te dejo a 500m de altura.', 'warning')
end

-- ---------------------------------------------------------------------------
-- Noclip
-- ---------------------------------------------------------------------------

---@return boolean estado nuevo
function Actions.toggleNoclip()
    noclip = not noclip
    local ped = cache.ped
    local vehicle = GetVehiclePedIsIn(ped, false)
    local entity = vehicle ~= 0 and vehicle or ped

    SetEntityInvincible(entity, noclip)
    SetEntityVisible(ped, not noclip, false)
    SetEntityCollision(entity, not noclip, not noclip)
    FreezeEntityPosition(entity, noclip)
    SetPlayerInvincible(cache.playerId, noclip)

    if not noclip then
        SetEntityVisible(ped, not invisible, false)
        SetEntityInvincible(entity, godmode)
        SetPlayerInvincible(cache.playerId, godmode)
        return false
    end

    CreateThread(function()
        while noclip do
            local current = cache.ped
            local currentVehicle = GetVehiclePedIsIn(current, false)
            local moved = currentVehicle ~= 0 and currentVehicle or current
            local speed = NOCLIP_SPEEDS[noclipSpeed]
            local coords = GetEntityCoords(moved)
            local camRot = GetGameplayCamRot(2)
            local heading = camRot.z
            local pitch = camRot.x

            DisableControlAction(0, 21, true)  -- sprint
            DisableControlAction(0, 22, true)  -- salto
            DisableControlAction(0, 24, true)  -- disparo
            DisableControlAction(0, 25, true)  -- apuntar
            DisableControlAction(0, 30, true)  -- mover X
            DisableControlAction(0, 31, true)  -- mover Y
            DisableControlAction(0, 36, true)  -- agacharse

            -- Rueda del raton: velocidad
            if IsControlJustPressed(0, 15) then -- scroll arriba
                noclipSpeed = math.min(noclipSpeed + 1, #NOCLIP_SPEEDS)
                notify(('Velocidad noclip: %s'):format(NOCLIP_SPEEDS[noclipSpeed]))
            elseif IsControlJustPressed(0, 14) then -- scroll abajo
                noclipSpeed = math.max(noclipSpeed - 1, 1)
                notify(('Velocidad noclip: %s'):format(NOCLIP_SPEEDS[noclipSpeed]))
            end

            local dx, dy, dz = 0.0, 0.0, 0.0
            local forward = IsControlPressed(0, 32) and 1 or 0 -- W
            local back = IsControlPressed(0, 33) and 1 or 0    -- S
            local left = IsControlPressed(0, 34) and 1 or 0    -- A
            local right = IsControlPressed(0, 35) and 1 or 0    -- D

            if forward + back + left + right > 0 then
                local rad = math.rad(heading)
                local pitchRad = math.rad(pitch)
                local fx = -math.sin(rad) * math.cos(pitchRad)
                local fy = math.cos(rad) * math.cos(pitchRad)
                local fz = math.sin(pitchRad)

                dx = (forward - back) * fx + (right - left) * math.cos(rad)
                dy = (forward - back) * fy + (right - left) * math.sin(rad)
                dz = (forward - back) * fz
            end

            if IsControlPressed(0, 22) then dz = dz + 1.0 end   -- espacio: subir
            if IsControlPressed(0, 36) then dz = dz - 1.0 end   -- ctrl: bajar

            if dx ~= 0.0 or dy ~= 0.0 or dz ~= 0.0 then
                local newCoords = vec3(coords.x + dx * speed, coords.y + dy * speed, coords.z + dz * speed)
                SetEntityCoordsNoOffset(moved, newCoords.x, newCoords.y, newCoords.z, true, true, true)
            end

            SetEntityHeading(current, heading)
            Wait(0)
        end
    end)

    return true
end

---@return boolean
function Actions.toggleGodmode()
    godmode = not godmode
    SetEntityInvincible(cache.ped, godmode)
    SetPlayerInvincible(cache.playerId, godmode)
    SetEntityProofs(cache.ped, godmode, godmode, godmode, godmode, godmode, godmode, godmode, godmode)
    return godmode
end

---@return boolean
function Actions.toggleInvisible()
    invisible = not invisible
    SetEntityVisible(cache.ped, not invisible, false)
    SetEntityAlpha(cache.ped, invisible and 0 or 255, false)
    return invisible
end

-- ---------------------------------------------------------------------------
-- Espectar
-- ---------------------------------------------------------------------------

---@param serverId number
function Actions.spectate(serverId)
    if spectating then
        Actions.stopSpectate()
        if spectateTarget == serverId then return false end
    end

    local playerId = GetPlayerFromServerId(serverId)

    -- El ped solo existe si el objetivo esta en scope: primero hay que acercarse
    if playerId == -1 or not DoesEntityExist(GetPlayerPed(playerId)) then
        notify('Acercandome al jugador para poder espectarlo...', 'inform')
        local coords = lib.callback.await('dwk_tablet:getPlayerCoords', false, serverId)
        if not coords then
            notify('No se pudo localizar al jugador.', 'error')
            return false
        end

        Actions.teleport({ x = coords.x, y = coords.y, z = coords.z + 3.0 })

        local attempts = 0
        repeat
            Wait(100)
            playerId = GetPlayerFromServerId(serverId)
            attempts += 1
        until (playerId ~= -1 and DoesEntityExist(GetPlayerPed(playerId))) or attempts > 50
    end

    if playerId == -1 or not DoesEntityExist(GetPlayerPed(playerId)) then
        notify('El jugador no esta en tu zona de red.', 'error')
        return false
    end

    spectating = true
    spectateTarget = serverId

    SetEntityVisible(cache.ped, false, false)
    SetEntityInvincible(cache.ped, true)
    NetworkSetInSpectatorMode(true, GetPlayerPed(playerId))

    notify('Espectando. Vuelve a pulsar para salir.', 'success')
    return true
end

function Actions.stopSpectate()
    if not spectating then return false end

    spectating = false
    spectateTarget = nil

    NetworkSetInSpectatorMode(false, cache.ped)
    SetEntityVisible(cache.ped, not invisible, false)
    SetEntityInvincible(cache.ped, godmode)

    notify('Has dejado de espectar.', 'inform')
    return false
end

-- ---------------------------------------------------------------------------
-- Nombres sobre los jugadores cercanos
-- ---------------------------------------------------------------------------

---@return boolean
function Actions.toggleNames()
    showNames = not showNames
    if not showNames then return false end

    CreateThread(function()
        while showNames do
            for _, playerId in ipairs(GetActivePlayers()) do
                if playerId ~= cache.playerId then
                    local ped = GetPlayerPed(playerId)
                    if DoesEntityExist(ped) then
                        local coords = GetEntityCoords(ped)
                        local distance = #(GetEntityCoords(cache.ped) - coords)

                        if distance < 100.0 then
                            local serverId = GetPlayerServerId(playerId)
                            local text = ('[%d] %s'):format(serverId, GetPlayerName(playerId))

                            SetDrawOrigin(coords.x, coords.y, coords.z + 1.1, 0)
                            SetTextScale(0.0, 0.32)
                            SetTextFont(4)
                            SetTextCentre(true)
                            SetTextColour(180, 220, 255, 220)
                            SetTextOutline()
                            BeginTextCommandDisplayText('STRING')
                            AddTextComponentSubstringPlayerName(text)
                            EndTextCommandDisplayText(0.0, 0.0)
                            ClearDrawOrigin()
                        end
                    end
                end
            end
            Wait(0)
        end
    end)

    return true
end

-- ---------------------------------------------------------------------------
-- Vehiculo actual
-- ---------------------------------------------------------------------------

---@return number? vehiculo del jugador o el mas cercano
local function currentVehicle()
    local vehicle = GetVehiclePedIsIn(cache.ped, false)
    if vehicle ~= 0 then return vehicle end

    vehicle = lib.getClosestVehicle(GetEntityCoords(cache.ped), 8.0, true)
    return vehicle and vehicle ~= 0 and vehicle or nil
end

Actions.currentVehicle = currentVehicle

function Actions.repairVehicle()
    local vehicle = currentVehicle()
    if not vehicle then notify('No hay ningun vehiculo cerca.', 'error') return end

    SetVehicleUndriveable(vehicle, false)
    SetVehicleFixed(vehicle)
    SetVehicleDeformationFixed(vehicle)
    SetVehicleEngineHealth(vehicle, 1000.0)
    SetVehicleBodyHealth(vehicle, 1000.0)
    SetVehiclePetrolTankHealth(vehicle, 1000.0)
    SetVehicleDirtLevel(vehicle, 0.0)
    SetVehicleEngineOn(vehicle, true, true, false)

    for tyre = 0, 7 do SetVehicleTyreFixed(vehicle, tyre) end
    for window = 0, 7 do FixVehicleWindow(vehicle, window) end

    notify('Vehiculo reparado.', 'success')
end

function Actions.cleanVehicle()
    local vehicle = currentVehicle()
    if not vehicle then notify('No hay ningun vehiculo cerca.', 'error') return end

    SetVehicleDirtLevel(vehicle, 0.0)
    WashDecalsFromVehicle(vehicle, 1.0)
    notify('Vehiculo limpiado.', 'success')
end

function Actions.maxTuneVehicle()
    local vehicle = currentVehicle()
    if not vehicle then notify('No hay ningun vehiculo cerca.', 'error') return end

    SetVehicleModKit(vehicle, 0)

    for mod = 0, 49 do
        local count = GetNumVehicleMods(vehicle, mod)
        if count > 0 then SetVehicleMod(vehicle, mod, count - 1, false) end
    end

    ToggleVehicleMod(vehicle, 18, true)  -- turbo
    ToggleVehicleMod(vehicle, 22, true)  -- xenon
    SetVehicleWheelType(vehicle, 7)
    SetVehicleWindowTint(vehicle, 1)
    SetVehicleTyresCanBurst(vehicle, false)

    notify('Vehiculo tuneado al maximo.', 'success')
end

function Actions.deleteVehicle()
    local vehicle = currentVehicle()
    if not vehicle then notify('No hay ningun vehiculo cerca.', 'error') return end

    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    local ok, message = lib.callback.await('dwk_tablet:deleteVehicle', false, netId)
    notify(message or (ok and 'Vehiculo eliminado.' or 'No se pudo eliminar.'), ok and 'success' or 'error')
end

function Actions.refuelVehicle()
    local vehicle = currentVehicle()
    if not vehicle then notify('No hay ningun vehiculo cerca.', 'error') return end

    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    local ok, message = lib.callback.await('dwk_tablet:refuelVehicle', false, netId)
    notify(message or (ok and 'Deposito lleno.' or 'No se pudo repostar.'), ok and 'success' or 'error')
end

function Actions.flipVehicle()
    local vehicle = currentVehicle()
    if not vehicle then notify('No hay ningun vehiculo cerca.', 'error') return end

    SetVehicleOnGroundProperly(vehicle)
    notify('Vehiculo enderezado.', 'success')
end

-- ---------------------------------------------------------------------------
-- Varios
-- ---------------------------------------------------------------------------

function Actions.clearWeapons()
    RemoveAllPedWeapons(cache.ped, true)
    notify('Armas del ped eliminadas (el inventario no se toca).', 'success')
end

---@return string
function Actions.copyCoords()
    local coords = GetEntityCoords(cache.ped)
    local heading = GetEntityHeading(cache.ped)
    return ('vec4(%.2f, %.2f, %.2f, %.2f)'):format(coords.x, coords.y, coords.z, heading)
end

---@return table estado de los toggles para la interfaz
function Actions.getState()
    return {
        noclip = noclip,
        godmode = godmode,
        invisible = invisible,
        names = showNames,
        spectating = spectating,
        spectateTarget = spectateTarget,
    }
end
