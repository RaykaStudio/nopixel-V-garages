local FUEL = { 'cdn-fuel', 'ox_fuel', 'LegacyFuel', 'ps-fuel', 'lc_fuel' }

local function fuelResource()
    for _, name in ipairs(FUEL) do
        if GetResourceState(name) == 'started' then return name end
    end
end

function GetFuel(vehicle)
    local state = Entity(vehicle).state.fuel
    if type(state) == 'number' then return state end
    return GetVehicleFuelLevel(vehicle)
end

function SetFuel(vehicle, level)
    level = math.max(0.0, math.min(100.0, tonumber(level) or 100.0)) + 0.0
    local resource = fuelResource()
    if resource and resource ~= 'ox_fuel' then
        pcall(function() exports[resource]:SetFuel(vehicle, level) end)
    end
    SetVehicleFuelLevel(vehicle, level)
    Entity(vehicle).state:set('fuel', level, true)
end

function GetProps(vehicle)
    local core = Bridge.Core()
    if Bridge.Framework == 'esx' and core and core.Game and core.Game.GetVehicleProperties then
        return core.Game.GetVehicleProperties(vehicle)
    elseif core and core.Functions and core.Functions.GetVehicleProperties then
        return core.Functions.GetVehicleProperties(vehicle)
    end
    return lib.getVehicleProperties(vehicle)
end

function SetProps(vehicle, props)
    if type(props) ~= 'table' or next(props) == nil then return end
    local core = Bridge.Core()
    if Bridge.Framework == 'esx' and core and core.Game and core.Game.SetVehicleProperties then
        core.Game.SetVehicleProperties(vehicle, props)
    elseif core and core.Functions and core.Functions.SetVehicleProperties then
        core.Functions.SetVehicleProperties(vehicle, props)
    else
        lib.setVehicleProperties(vehicle, props)
    end
end

function GiveKeys(vehicle, plate)
    TriggerEvent('vehiclekeys:client:SetOwner', plate)
    TriggerServerEvent('qb-vehiclekeys:server:AcquireVehicleKeys', plate)
    if GetResourceState('qbx_vehiclekeys') == 'started' then TriggerEvent('qbx_vehiclekeys:client:GiveKeys', plate) end
    SetVehicleDoorsLocked(vehicle, 1)
end

function SpawnGarageVehicle(result)
    local model = tonumber(result.model) or joaat(tostring(result.model))
    if not IsModelInCdimage(model) or not IsModelAVehicle(model) then return false end
    lib.requestModel(model, 10000)
    local s = result.spawn
    local vehicle = CreateVehicle(model, s.x, s.y, s.z + 0.6, s.w + 0.0, true, true)
    local timeout = GetGameTimer() + 5000
    while not DoesEntityExist(vehicle) and GetGameTimer() < timeout do Wait(10) end
    if not DoesEntityExist(vehicle) then return false end
    SetModelAsNoLongerNeeded(model)
    SetEntityHeading(vehicle, s.w + 0.0)
    if VehicleKind(vehicle) == 'car' then SetVehicleOnGroundProperly(vehicle) end
    SetEntityAsMissionEntity(vehicle, true, true)
    SetVehicleHasBeenOwnedByPlayer(vehicle, true)
    SetVehicleNeedsToBeHotwired(vehicle, false)
    SetVehRadioStation(vehicle, 'OFF')
    SetProps(vehicle, result.props)
    SetVehicleNumberPlateText(vehicle, result.plate)
    if result.livery and result.livery > 0 then SetVehicleLivery(vehicle, result.livery) end
    if result.engine then SetVehicleEngineHealth(vehicle, math.max(100.0, result.engine + 0.0)) end
    if result.body then SetVehicleBodyHealth(vehicle, math.max(100.0, result.body + 0.0)) end
    SetVehicleDirtLevel(vehicle, 0.0)
    SetFuel(vehicle, result.fuel or 100.0)
    GiveKeys(vehicle, result.plate)
    TriggerServerEvent('garages:server:spawned', result.plate, NetworkGetNetworkIdFromEntity(vehicle))
    return true
end
