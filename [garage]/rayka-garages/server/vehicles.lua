Vehicles = {}

local isEsx = Bridge.Framework == 'esx'
local decode = Garages.Decode

local AIR = { aircraft = true, plane = true, planes = true, heli = true, helicopter = true, helicopters = true, air = true }

local function kindOf(value)
    value = tostring(value or ''):lower()
    if value == 'boat' or value == 'boats' then return 'boat' end
    if AIR[value] then return 'air' end
    return 'car'
end

local function pct(value, scale)
    value = tonumber(value)
    if not value then return 100 end
    return math.max(0, math.min(100, math.floor(value / scale + 0.5)))
end

function Vehicles.Trim(plate)
    return (tostring(plate or ''):gsub('^%s+', ''):gsub('%s+$', ''))
end

function Vehicles.InWorld()
    local out = {}
    for _, entity in ipairs(GetAllVehicles()) do
        if DoesEntityExist(entity) then
            out[Vehicles.Trim(GetVehicleNumberPlateText(entity)):upper()] = entity
        end
    end
    return out
end

local function shapeEsx(row)
    local props = decode(row.vehicle, {})
    return {
        plate = row.plate,
        owner = row.owner,
        model = props.model,
        props = props,
        job = row.job ~= '' and row.job or nil,
        kind = kindOf(row.type),
        stored = row.stored == 1 or row.stored == true,
        garage = tonumber(row.parking),
        impounded = row.pound ~= nil and row.pound ~= '',
        fuel = pct(props.fuelLevel, 1),
        engine = pct(props.engineHealth, 10),
        body = pct(props.bodyHealth, 10),
    }
end

local function shapeQb(row)
    local state = tonumber(row.state) or 0
    return {
        plate = row.plate,
        owner = row.citizenid,
        model = row.vehicle or tonumber(row.hash),
        props = decode(row.mods, {}),
        job = nil,
        kind = 'car',
        stored = state == 1,
        garage = tonumber(row.garage),
        impounded = state == 2,
        fuel = pct(row.fuel, 1),
        engine = pct(row.engine, 10),
        body = pct(row.body, 10),
    }
end

function Vehicles.Owned(identifier)
    local out = {}
    if isEsx then
        for _, row in ipairs(MySQL.query.await('SELECT owner, plate, vehicle, type, job, stored, parking, pound FROM owned_vehicles WHERE owner = ?', { identifier }) or {}) do
            out[#out + 1] = shapeEsx(row)
        end
    else
        for _, row in ipairs(MySQL.query.await('SELECT citizenid, plate, vehicle, hash, mods, garage, fuel, engine, body, state FROM player_vehicles WHERE citizenid = ?', { identifier }) or {}) do
            out[#out + 1] = shapeQb(row)
        end
    end
    return out
end

function Vehicles.Get(plate)
    if isEsx then
        local row = MySQL.single.await('SELECT owner, plate, vehicle, type, job, stored, parking, pound FROM owned_vehicles WHERE plate = ?', { plate })
        return row and shapeEsx(row) or nil
    end
    local row = MySQL.single.await('SELECT citizenid, plate, vehicle, hash, mods, garage, fuel, engine, body, state FROM player_vehicles WHERE plate = ?', { plate })
    return row and shapeQb(row) or nil
end

function Vehicles.Exists(plate)
    if isEsx then return MySQL.scalar.await('SELECT 1 FROM owned_vehicles WHERE plate = ?', { plate }) ~= nil end
    return MySQL.scalar.await('SELECT 1 FROM player_vehicles WHERE plate = ?', { plate }) ~= nil
end

function Vehicles.Park(plate, garageId, props, health)
    local encoded = type(props) == 'table' and json.encode(props) or nil
    if isEsx then
        return MySQL.update.await('UPDATE owned_vehicles SET stored = 1, parking = ?, pound = NULL, vehicle = COALESCE(?, vehicle) WHERE plate = ?', { tostring(garageId), encoded, plate }) > 0
    end
    return MySQL.update.await('UPDATE player_vehicles SET state = 1, garage = ?, mods = COALESCE(?, mods), fuel = ?, engine = ?, body = ? WHERE plate = ?', {
        tostring(garageId), encoded, health.fuel, health.engine, health.body, plate,
    }) > 0
end

function Vehicles.TakeOut(plate)
    if isEsx then
        return MySQL.update.await('UPDATE owned_vehicles SET stored = 0, pound = NULL WHERE plate = ?', { plate }) > 0
    end
    return MySQL.update.await('UPDATE player_vehicles SET state = 0 WHERE plate = ?', { plate }) > 0
end

function Vehicles.ReleaseGarage(garageId)
    if isEsx then
        MySQL.update.await('UPDATE owned_vehicles SET stored = 0 WHERE parking = ? AND stored = 1', { tostring(garageId) })
    else
        MySQL.update.await('UPDATE player_vehicles SET state = 0 WHERE garage = ? AND state = 1', { tostring(garageId) })
    end
end
