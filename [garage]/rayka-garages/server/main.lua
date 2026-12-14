local pending = {}
local holders = {}
local LETTERS = 'ABCDEFGHJKLMNPRSTUVWXYZ'

local function makePlate(seed)
    local n = seed & 0x7FFFFFFF
    local function nextValue(range)
        n = (n * 1103515245 + 12345) & 0x7FFFFFFF
        return (n >> 8) % range
    end
    local function letter()
        local i = nextValue(#LETTERS) + 1
        return LETTERS:sub(i, i)
    end
    return ('%d%d%s%s%s%d%d%d'):format(nextValue(10), nextValue(10), letter(), letter(), letter(), nextValue(10), nextValue(10), nextValue(10))
end

local function fleetPlate(identifier, garageId, model)
    return makePlate(GetHashKey(('%s:%s:%s'):format(identifier, garageId, model)))
end

local function plateFree(plate, identifier)
    local holder = MySQL.scalar.await('SELECT out_by FROM gtadev_garage_fleet WHERE plate = ?', { plate })
    if holder and holder ~= identifier then return false end
    return not Vehicles.Exists(plate)
end

local function freshPlate(identifier, garageId, model)
    local plate = fleetPlate(identifier, garageId, model)
    if plateFree(plate, identifier) then return plate end
    for _ = 1, 20 do
        plate = makePlate(math.random(0, 0x7FFFFFFF))
        if plateFree(plate, identifier) then return plate end
    end
    return plate
end

function Garages.Public(garage)
    return {
        id = garage.id,
        name = garage.name,
        kind = garage.kind,
        access = garage.access,
        jobs = garage.jobs,
        blip = garage.blip,
        kiosk = garage.kiosk,
        spaces = garage.spaces,
        fee = garage.fee,
    }
end

function Garages.Snapshot()
    local out = {}
    for _, garage in pairs(Garages.list) do out[#out + 1] = Garages.Public(garage) end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

function Garages.Sync(target)
    TriggerClientEvent('garages:client:sync', target or -1, Garages.Snapshot())
end

AddEventHandler('garages:server:ready', function() Garages.Sync() end)

lib.callback.register('garages:snapshot', function()
    while not Garages.ready do Wait(100) end
    return Garages.Snapshot()
end)

local function jobGrade(garage, job)
    for _, entry in ipairs(garage.jobs or {}) do
        if entry.name == job.name then return tonumber(entry.grade) or 0 end
    end
end

local function canUse(src, garage)
    if garage.access ~= 'job' then return true end
    local job = Bridge.GetJob(src)
    if not job then return false end
    local need = jobGrade(garage, job)
    if not need or (job.grade or 0) < need then return false end
    return job.onDuty ~= false
end

local function nearKiosk(src, garage)
    if not garage.kiosk then return false end
    local k = garage.kiosk
    return #(GetEntityCoords(GetPlayerPed(src)) - vector3(k.x, k.y, k.z)) <= Config.KioskRange + 2.0
end

function Garages.InSpace(space, pos, margin)
    local dx, dy = pos.x - space.x, pos.y - space.y
    local r = math.rad(space.h or 0.0)
    local forward = -dx * math.sin(r) + dy * math.cos(r)
    local side = dx * math.cos(r) + dy * math.sin(r)
    return math.abs(forward) <= (space.l or 5.6) / 2 + margin
        and math.abs(side) <= (space.w or 2.9) / 2 + margin
        and math.abs(pos.z - (space.z or pos.z)) < 4.0
end

local function statusOf(v, garage, world)
    if v.stored and v.garage == garage.id then return 'here' end
    if v.stored and Garages.list[v.garage] then return 'other', Garages.list[v.garage].name end
    if world[v.plate:upper()] then return 'out' end
    return 'impound'
end

local function personalFor(garage, job, v)
    if garage.access == 'impound' then return true end
    if v.kind ~= garage.kind then return false end
    if garage.access == 'job' then
        if v.job then return job and v.job == job.name end
        return v.garage == garage.id
    end
    return v.job == nil
end

local function fleetOut(identifier, garageId)
    local out = {}
    for _, row in ipairs(MySQL.query.await('SELECT plate, model FROM gtadev_garage_fleet WHERE out_by = ? AND garage = ?', { identifier, garageId }) or {}) do
        out[row.model] = row.plate
    end
    return out
end

local function listFor(src, garage)
    local identifier = Bridge.GetIdentifier(src)
    local job = Bridge.GetJob(src)
    local world = Vehicles.InWorld()
    local out = {}

    for _, v in ipairs(Vehicles.Owned(identifier)) do
        if personalFor(garage, job, v) then
            local status, where = statusOf(v, garage, world)
            out[#out + 1] = {
                id = 'own:' .. v.plate,
                plate = v.plate,
                model = v.model,
                status = status,
                where = where,
                fuel = v.fuel,
                engine = v.engine,
                body = v.body,
                personal = true,
            }
        end
    end

    if garage.access == 'job' and job then
        local grade = job.grade or 0
        local taken = fleetOut(identifier, garage.id)
        for i, f in ipairs(garage.fleet or {}) do
            if grade >= (tonumber(f.grade) or 0) or Bridge.HasPermission(src, Config.AdminLevel) then
                out[#out + 1] = {
                    id = 'fleet:' .. i,
                    plate = taken[f.model] or fleetPlate(identifier, garage.id, f.model),
                    model = f.model,
                    label = f.label,
                    status = taken[f.model] and 'out' or 'fleet',
                    fuel = 100,
                    engine = 100,
                    body = 100,
                    fleet = true,
                }
            end
        end
    end

    return out
end

lib.callback.register('garages:open', function(src, data)
    local garage = Garages.list[tonumber(data and data.garage) or 0]
    if not garage then return { ok = false, error = 'This garage no longer exists.' } end
    if not canUse(src, garage) then return { ok = false, error = 'You cannot use this garage.' } end
    if not nearKiosk(src, garage) then return { ok = false, error = 'Walk up to the screen.' } end
    local style = Config.Kiosks[garage.kiosk and garage.kiosk.style or 'np'] or Config.Kiosks.np
    return {
        ok = true,
        garage = { id = garage.id, name = garage.name, kind = garage.kind, access = garage.access, fee = garage.fee, title = style.title, style = garage.kiosk and garage.kiosk.style or 'np' },
        vehicles = listFor(src, garage),
    }
end)

local function charge(src, amount, reason)
    if amount <= 0 then return true end
    if Bridge.RemoveMoney(src, 'bank', amount, reason) then return true end
    return Bridge.RemoveMoney(src, 'cash', amount, reason)
end

lib.callback.register('garages:takeout', function(src, data)
    local garage = Garages.list[tonumber(data and data.garage) or 0]
    if not garage then return { ok = false, error = 'This garage no longer exists.' } end
    if not canUse(src, garage) then return { ok = false, error = 'You cannot use this garage.' } end
    if not nearKiosk(src, garage) then return { ok = false, error = 'Walk up to the screen.' } end
    local space = garage.spaces[tonumber(data.space) or 0]
    if not space then return { ok = false, error = 'Every space is taken. Clear one first.' } end
    local spawn = { x = space.x, y = space.y, z = space.z, w = space.h or 0.0 }
    local identifier = Bridge.GetIdentifier(src)
    local id = tostring(data.id or '')

    local fleetIndex = tonumber(id:match('^fleet:(%d+)$'))
    if fleetIndex then
        if garage.access ~= 'job' then return { ok = false, error = 'That vehicle does not exist.' } end
        local f = garage.fleet[fleetIndex]
        local job = Bridge.GetJob(src)
        if not f or not job then return { ok = false, error = 'That vehicle does not exist.' } end
        if (job.grade or 0) < (tonumber(f.grade) or 0) and not Bridge.HasPermission(src, Config.AdminLevel) then
            return { ok = false, error = 'Your rank cannot take that vehicle.' }
        end
        if fleetOut(identifier, garage.id)[f.model] then return { ok = false, error = 'You already have that vehicle out.' } end
        local plate = freshPlate(identifier, garage.id, f.model)
        MySQL.insert.await('INSERT INTO gtadev_garage_fleet (plate, garage, model, job, out_by) VALUES (?, ?, ?, ?, ?)', { plate, garage.id, f.model, job.name, identifier })
        pending[plate] = { src = src, fleet = job.name }
        holders[src] = identifier
        return { ok = true, model = f.model, plate = plate, livery = tonumber(f.livery) or 0, spawn = spawn, fuel = 100, engine = 1000, body = 1000 }
    end

    local plate = id:match('^own:(.+)$')
    local v = plate and Vehicles.Get(plate)
    if not v or v.owner ~= identifier then return { ok = false, error = 'That vehicle does not exist.' } end
    if Vehicles.InWorld()[Vehicles.Trim(plate):upper()] then return { ok = false, error = 'That vehicle is already out in the city.' } end

    if garage.access == 'impound' then
        if v.stored and Garages.list[v.garage] then return { ok = false, error = 'That vehicle is parked in a garage.' } end
        if not charge(src, garage.fee or Config.ImpoundFee, 'Impound release') then
            return { ok = false, error = ('You need $%s to release this vehicle.'):format(garage.fee or Config.ImpoundFee) }
        end
    else
        if not v.stored or v.garage ~= garage.id then return { ok = false, error = 'That vehicle is not parked here.' } end
    end

    Vehicles.TakeOut(plate)
    pending[plate] = { src = src }
    return {
        ok = true,
        model = v.model,
        plate = plate,
        props = v.props,
        spawn = spawn,
        fuel = v.fuel,
        engine = v.engine * 10,
        body = v.body * 10,
        paid = garage.access == 'impound' and (garage.fee or Config.ImpoundFee) or nil,
    }
end)

RegisterNetEvent('garages:server:spawned', function(plate, net)
    local src = source
    if type(plate) ~= 'string' then return end
    local entry = pending[plate]
    if not entry or entry.src ~= src then return end
    pending[plate] = nil
    local entity = NetworkGetEntityFromNetworkId(tonumber(net) or 0)
    if not entity or entity == 0 or not DoesEntityExist(entity) then return end
    local state = Entity(entity).state
    state:set('fobs', { [tostring(src)] = true }, true)
    state:set('owner', Bridge.GetIdentifier(src), true)
    if entry.fleet then
        state:set('fleet', entry.fleet, true)
        state:set('pdFleet', true, true)
    end
end)

lib.callback.register('garages:park', function(src, data)
    local garage = Garages.list[tonumber(data and data.garage) or 0]
    if not garage then return { ok = false, error = 'This garage no longer exists.' } end
    if garage.access == 'impound' then return { ok = false, error = 'You cannot park at the impound lot.' } end
    if not canUse(src, garage) then return { ok = false, error = 'You cannot park here.' } end
    local entity = NetworkGetEntityFromNetworkId(tonumber(data.net) or 0)
    if not entity or entity == 0 or not DoesEntityExist(entity) or GetEntityType(entity) ~= 2 then
        return { ok = false, error = 'Drive into a space first.' }
    end
    local pos = GetEntityCoords(entity)
    local inside = false
    for _, space in ipairs(garage.spaces or {}) do
        if Garages.InSpace(space, pos, 1.5) then inside = true break end
    end
    if not inside then return { ok = false, error = 'Drive into a space first.' } end
    for seat = -1, 15 do
        local ped = GetPedInVehicleSeat(entity, seat)
        if ped ~= 0 and ped ~= GetPlayerPed(src) then return { ok = false, error = 'Everyone has to get out first.' } end
    end

    local plate = Vehicles.Trim(GetVehicleNumberPlateText(entity))
    local identifier = Bridge.GetIdentifier(src)

    local fleet = MySQL.single.await('SELECT plate, garage, job, out_by FROM gtadev_garage_fleet WHERE plate = ?', { plate })
    if fleet then
        local job = Bridge.GetJob(src)
        if garage.access ~= 'job' or not job or job.name ~= fleet.job then return { ok = false, error = 'Return this vehicle to its own garage.' } end
        MySQL.update.await('DELETE FROM gtadev_garage_fleet WHERE plate = ?', { plate })
        DeleteEntity(entity)
        return { ok = true, message = 'Vehicle returned to the fleet.' }
    end

    local v = Vehicles.Get(plate)
    if not v or v.owner ~= identifier then return { ok = false, error = 'You do not own this vehicle.' } end
    local kind = tostring(data.kind or 'car')
    if kind ~= garage.kind then return { ok = false, error = ('This garage only keeps %s.'):format(Config.Kinds[garage.kind].label:lower()) } end
    if garage.access == 'job' then
        local job = Bridge.GetJob(src)
        if v.job and (not job or v.job ~= job.name) then return { ok = false, error = 'This vehicle belongs to another job.' } end
    elseif v.job then
        return { ok = false, error = 'Park job vehicles at their job garage.' }
    end

    local health = type(data.health) == 'table' and data.health or {}
    local props = type(data.props) == 'table' and data.props or nil
    if props then props.plate = v.plate end
    Vehicles.Park(v.plate, garage.id, props, {
        fuel = math.max(0, math.min(100, tonumber(health.fuel) or 100)),
        engine = math.max(0, math.min(1000, tonumber(health.engine) or 1000)),
        body = math.max(0, math.min(1000, tonumber(health.body) or 1000)),
    })
    DeleteEntity(entity)
    return { ok = true, message = ('Parked in %s.'):format(garage.name) }
end)

AddEventHandler('playerDropped', function()
    local identifier = holders[source]
    holders[source] = nil
    if identifier then MySQL.update('DELETE FROM gtadev_garage_fleet WHERE out_by = ?', { identifier }) end
end)

exports('Label', function(id)
    local garage = Garages.list[tonumber(id) or 0]
    return garage and garage.name or nil
end)

exports('GetGarages', function()
    return Garages.Snapshot()
end)
