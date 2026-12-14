local nearby = {}
local prompt = false
local parking = false

local function showPrompt(on)
    if on == prompt then return end
    prompt = on
    if on then
        exports.ui:displayTextUI('Park', 'E')
    else
        exports.ui:hideTextUI()
    end
end

CreateThread(function()
    while true do
        local list = {}
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped and not IsGarageEditing() then
            local pos = GetEntityCoords(vehicle)
            local kind = VehicleKind(vehicle)
            for _, garage in ipairs(GarageList) do
                if garage.access ~= 'impound' and garage.kind == kind and #(garage.spaces or {}) > 0 and CanUseGarage(garage) then
                    for i, space in ipairs(garage.spaces) do
                        if #(pos - vector3(space.x, space.y, space.z)) < Config.SpaceRange then
                            list[#list + 1] = { garage = garage, space = space, index = i }
                        end
                    end
                end
            end
        end
        nearby = list
        Wait(#list > 0 and 250 or 1000)
    end
end)

local function park(garage, vehicle)
    parking = true
    showPrompt(false)
    local ped = PlayerPedId()
    local props = GetProps(vehicle)
    local health = {
        fuel = GetFuel(vehicle),
        engine = GetVehicleEngineHealth(vehicle),
        body = GetVehicleBodyHealth(vehicle),
    }
    local kind = VehicleKind(vehicle)
    SetVehicleEngineOn(vehicle, false, true, true)
    TaskLeaveVehicle(ped, vehicle, 0)
    local timeout = GetGameTimer() + 3500
    while IsPedInVehicle(ped, vehicle, false) and GetGameTimer() < timeout do Wait(50) end
    local result = lib.callback.await('garages:park', false, {
        garage = garage.id,
        net = NetworkGetNetworkIdFromEntity(vehicle),
        props = props,
        health = health,
        kind = kind,
    }) or {}
    Bridge.Notify(result.message or result.error or 'The vehicle could not be parked.', result.ok and 'success' or 'error')
    if result.ok then PlaySoundFrontend(-1, 'Remote_Control_Fob', 'PI_Menu_Sounds', true) end
    parking = false
end

CreateThread(function()
    while true do
        if #nearby == 0 or parking then
            showPrompt(false)
            Wait(300)
        else
            local ped = PlayerPedId()
            local vehicle = GetVehiclePedIsIn(ped, false)
            local inside
            if vehicle ~= 0 then
                local pos = GetEntityCoords(vehicle)
                local slow = GetEntitySpeed(vehicle) < 1.2
                for _, entry in ipairs(nearby) do
                    local hit = slow and not inside and InSpace(entry.space, pos, 0.6)
                    if hit then inside = entry end
                    if #(pos - vector3(entry.space.x, entry.space.y, entry.space.z)) < 30.0 then
                        if hit then
                            DrawSpace(entry.space, 255, 255, 255, 235)
                        else
                            DrawSpace(entry.space, 255, 255, 255, 70)
                        end
                    end
                end
            end
            showPrompt(inside ~= nil)
            if inside then
                DisableControlAction(0, 86, true)
                if IsDisabledControlJustPressed(0, 86) or IsControlJustPressed(0, 38) then
                    CreateThread(function() park(inside.garage, vehicle) end)
                end
            end
            Wait(0)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and prompt then exports.ui:hideTextUI() end
end)
