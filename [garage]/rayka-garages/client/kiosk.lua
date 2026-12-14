local kiosks = {}
local isOpen = false
local camera = nil
local tracking = 0
local active = nil
local twin = nil

local function cross(a, b)
    return vector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end

local function styleOf(garage)
    return Config.Kiosks[garage.kiosk and garage.kiosk.style or 'np'] or Config.Kiosks.np
end

local function cornersOf(entity, style, pad)
    local out = {}
    pad = pad or 0.0
    for key, offset in pairs(style.screen) do
        local x = offset.x + (offset.x < 0 and -pad or pad)
        local z = offset.z + (key:sub(1, 1) == 't' and pad or -pad)
        out[key] = GetOffsetFromEntityInWorldCoords(entity, x, offset.y, z)
    end
    return out
end

local function project(corners)
    local pts = {}
    for key, p in pairs(corners) do
        local visible, x, y = GetScreenCoordFromWorldCoord(p.x, p.y, p.z)
        if not visible then return nil end
        pts[key] = { x = x, y = y }
    end
    return pts
end

local function showTwin(entity, style)
    if twin or not IsModelInCdimage(style.off) then return end
    lib.requestModel(style.off, 5000)
    local coords = GetEntityCoords(entity)
    local rot = GetEntityRotation(entity, 2)
    twin = CreateObjectNoOffset(style.off, coords.x, coords.y, coords.z, false, false, false)
    SetEntityRotation(twin, rot.x, rot.y, rot.z, 2, false)
    SetEntityCoordsNoOffset(twin, coords.x, coords.y, coords.z, false, false, false)
    SetEntityCollision(twin, false, false)
    FreezeEntityPosition(twin, true)
    SetModelAsNoLongerNeeded(style.off)
    SetEntityVisible(entity, false, false)
end

local function hideTwin(entity)
    if twin and DoesEntityExist(twin) then DeleteEntity(twin) end
    twin = nil
    if entity and DoesEntityExist(entity) then SetEntityVisible(entity, true, false) end
end

local function startCamera(entity, style)
    local cfg = Config.Camera
    local corners = cornersOf(entity, style)
    local center = (corners.tl + corners.tr + corners.bl + corners.br) / 4
    local up = corners.tl - corners.bl
    local normal = cross(corners.tr - corners.tl, up)
    normal = normal / #normal
    local toPed = GetEntityCoords(PlayerPedId()) - center
    if normal.x * toPed.x + normal.y * toPed.y + normal.z * toPed.z < 0 then normal = -normal end
    local distance = (#up / cfg.fill) / (2.0 * math.tan(math.rad(cfg.fov / 2.0)))
    local eye = center + normal * distance
    camera = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', eye.x, eye.y, eye.z, 0.0, 0.0, 0.0, cfg.fov, false, 0)
    PointCamAtCoord(camera, center.x, center.y, center.z)
    SetCamActive(camera, true)
    RenderScriptCams(true, true, cfg.easeIn, true, true)
    tracking = tracking + 1
    local mine = tracking
    local padded = cornersOf(entity, style, cfg.overscan)
    CreateThread(function()
        local last
        while tracking == mine do
            SetEntityLocallyInvisible(PlayerPedId())
            DisableAllControlActions(0)
            local rect = project(padded)
            if rect then
                local sum = rect.tl.x + rect.tl.y + rect.br.x + rect.br.y + rect.tr.x + rect.bl.y
                if not last or math.abs(sum - last) > 0.0004 then
                    GarageUi('garage:screen', rect)
                    last = sum
                end
            end
            Wait(0)
        end
    end)
end

local function stopCamera()
    tracking = tracking + 1
    if not camera then return end
    RenderScriptCams(false, true, Config.Camera.easeOut, true, true)
    local cam = camera
    camera = nil
    SetTimeout(Config.Camera.easeOut, function() DestroyCam(cam, false) end)
end

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    GarageUi('garage:close')
    hideTwin(active and active.entity)
    stopCamera()
    TriggerEvent('hud:client:setVisible', true)
    active = nil
end

function IsGarageScreenOpen()
    return isOpen
end

local function open(garage, entity)
    if isOpen or IsNuiFocused() or IsPauseMenuActive() then return end
    local style = styleOf(garage)
    isOpen = true
    active = { garage = garage.id, entity = entity }
    TriggerEvent('hud:client:setVisible', false)
    TaskTurnPedToFaceEntity(PlayerPedId(), entity, 600)
    startCamera(entity, style)
    local settle = GetGameTimer() + Config.Camera.easeIn + 60
    while GetGameTimer() < settle do Wait(0) end
    if not isOpen then return end
    SetNuiFocus(true, true)
    GarageUi('garage:open', {
        garage = garage.id,
        name = garage.name,
        title = style.title,
        style = garage.kiosk.style,
        access = garage.access,
        screen = project(cornersOf(entity, style, Config.Camera.overscan)),
    })
    showTwin(entity, style)
end

RegisterNUICallback('garage:close', function(_, cb)
    close()
    cb(true)
end)

RegisterNUICallback('garage:list', function(_, cb)
    if not active then return cb({ ok = false, error = 'Walk up to the screen.' }) end
    cb(lib.callback.await('garages:open', false, { garage = active.garage }) or { ok = false })
end)

RegisterNUICallback('garage:models', function(data, cb)
    local out = {}
    for _, model in ipairs(type(data) == 'table' and data.models or {}) do
        local hash = tonumber(model) or joaat(tostring(model))
        local known = IsModelInCdimage(hash) and IsModelAVehicle(hash)
        local display = known and GetDisplayNameFromVehicleModel(hash) or nil
        local label = display and GetLabelText(display) or nil
        out[tostring(model)] = {
            seats = known and GetVehicleModelNumberOfSeats(hash) or 0,
            code = type(model) == 'string' and not tonumber(model) and model:lower() or (display and display ~= 'CARNOTFOUND' and display:lower()) or nil,
            label = (label and label ~= 'NULL' and label) or (display ~= 'CARNOTFOUND' and display) or nil,
        }
    end
    cb(out)
end)

RegisterNUICallback('garage:takeout', function(data, cb)
    if not active then return cb({ ok = false, error = 'Walk up to the screen.' }) end
    local garage = GarageById(active.garage)
    if not garage then return cb({ ok = false, error = 'This garage no longer exists.' }) end
    local index = FreeSpace(garage)
    if not index then return cb({ ok = false, error = 'Every space is taken. Clear one first.' }) end
    local result = lib.callback.await('garages:takeout', false, { garage = garage.id, id = data and data.id, space = index }) or {}
    if not result.ok then return cb(result) end
    if not SpawnGarageVehicle(result) then return cb({ ok = false, error = 'The vehicle could not be spawned.' }) end
    cb({ ok = true, plate = result.plate, paid = result.paid })
end)

local function removeKiosk(id)
    local entity = kiosks[id]
    if not entity then return end
    if DoesEntityExist(entity.handle) then
        Bridge.Target.RemoveLocalEntity(entity.handle)
        DeleteEntity(entity.handle)
    end
    kiosks[id] = nil
end

local function kioskKey(garage)
    local k = garage.kiosk
    return ('%s:%.2f:%.2f:%.2f:%.1f'):format(k.style, k.x, k.y, k.z, k.h)
end

local function spawnKiosk(garage)
    local k = garage.kiosk
    local style = styleOf(garage)
    if not IsModelInCdimage(style.model) then return end
    lib.requestModel(style.model, 10000)
    local entity = CreateObjectNoOffset(style.model, k.x, k.y, k.z + 0.4, false, false, false)
    SetEntityHeading(entity, k.h)
    RequestCollisionAtCoord(k.x, k.y, k.z)
    local waited = 0
    while not HasCollisionLoadedAroundEntity(entity) and waited < 2000 do
        Wait(50)
        waited = waited + 50
    end
    if not PlaceObjectOnGroundProperly(entity) then SetEntityCoordsNoOffset(entity, k.x, k.y, k.z, false, false, false) end
    SetEntityRotation(entity, 0.0, 0.0, k.h, 2, false)
    FreezeEntityPosition(entity, true)
    SetEntityInvincible(entity, true)
    SetModelAsNoLongerNeeded(style.model)
    kiosks[garage.id] = { handle = entity, key = kioskKey(garage) }
    local id = garage.id
    Bridge.Target.AddLocalEntity(entity, {
        offset = style.prompt,
        options = {
            {
                name = 'garages_kiosk_' .. id,
                label = garage.access == 'impound' and 'Impound' or 'Garage',
                icon = 'fas fa-warehouse',
                distance = 2.0,
                canInteract = function()
                    local current = GarageById(id)
                    return current ~= nil and CanUseGarage(current)
                end,
                onSelect = function()
                    local current = GarageById(id)
                    if current then CreateThread(function() open(current, entity) end) end
                end,
            },
        },
    })
end

CreateThread(function()
    while true do
        local coords = GetEntityCoords(PlayerPedId())
        local seen = {}
        for _, garage in ipairs(GarageList) do
            if garage.kiosk then
                seen[garage.id] = true
                local current = kiosks[garage.id]
                if current and current.key ~= kioskKey(garage) and not (active and active.garage == garage.id) then
                    removeKiosk(garage.id)
                    current = nil
                end
                local near = #(coords - vector3(garage.kiosk.x, garage.kiosk.y, garage.kiosk.z)) < Config.KioskStream
                if near and not current then
                    spawnKiosk(garage)
                elseif not near and current then
                    removeKiosk(garage.id)
                end
            end
        end
        for id in pairs(kiosks) do
            if not seen[id] then removeKiosk(id) end
        end
        Wait(1500)
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if isOpen then SetNuiFocus(false, false) end
    hideTwin(active and active.entity)
    stopCamera()
    for id in pairs(kiosks) do
        if kiosks[id] and DoesEntityExist(kiosks[id].handle) then DeleteEntity(kiosks[id].handle) end
    end
end)
