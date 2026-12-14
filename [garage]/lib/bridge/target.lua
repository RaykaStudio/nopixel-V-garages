local Target = {}
Bridge.Target = Target

local forced = GetConvar('gtadev:target', 'auto')

if forced ~= 'auto' and forced ~= '' then
    Target.Name = forced
else
    for _, name in ipairs({ 'interact', 'ox_target', 'qb-target' }) do
        if Bridge.IsActive(name) then Target.Name = name break end
    end
end

local function allowed(opt)
    if opt.groups then
        local job, gang = Bridge.GetJob(), Bridge.GetGang()
        local ok = false
        local groups = type(opt.groups) == 'string' and { [opt.groups] = 0 } or opt.groups
        for name, grade in pairs(groups) do
            if type(name) == 'number' then name, grade = grade, 0 end
            if (job and job.name == name and job.grade >= grade) or (gang and gang.name == name and gang.grade >= grade) then
                ok = true
                break
            end
        end
        if not ok then return false end
    end

    if opt.items then
        local items = type(opt.items) == 'string' and { opt.items } or opt.items
        for key, value in pairs(items) do
            local name, count = key, value
            if type(key) == 'number' then name, count = value, 1 end
            if not Bridge.HasItem(name, count) then return false end
        end
    end

    return true
end

local function gate(opt, entity, distance, coords)
    if not allowed(opt) then return false end
    if opt.canInteract then return opt.canInteract(entity, distance, coords, opt.args) ~= false end
    return true
end

local function select(opt, entity, coords)
    if opt.onSelect then
        opt.onSelect(entity, coords, opt.args)
    elseif opt.serverEvent then
        TriggerServerEvent(opt.serverEvent, opt.args)
    elseif opt.event then
        TriggerEvent(opt.event, opt.args, entity)
    end
end

local function toOx(options)
    local out = {}
    for i, opt in ipairs(options) do
        out[i] = {
            name = opt.name or opt.label,
            label = opt.label,
            icon = opt.icon,
            distance = opt.distance,
            offset = opt.offset,
            offsetAbsolute = opt.offsetAbsolute,
            offsetSize = opt.offsetSize,
            canInteract = function(entity, distance, coords) return gate(opt, entity, distance, coords) end,
            onSelect = function(data) select(opt, data.entity, data.coords) end,
        }
    end
    return out
end

local function toQb(options)
    local out = {}
    for i, opt in ipairs(options) do
        out[i] = {
            num = i,
            label = opt.label,
            icon = opt.icon,
            canInteract = function(entity, distance) return gate(opt, entity, distance) end,
            action = function(entity) select(opt, entity, entity and GetEntityCoords(entity)) end,
        }
    end
    return out
end

local function toInteract(options)
    local out = {}
    for i, opt in ipairs(options) do
        out[i] = {
            name = opt.name or opt.label,
            label = opt.label,
            canInteract = function(entity, coords) return gate(opt, entity, nil, coords) end,
            action = function(entity, coords) select(opt, entity, coords) end,
        }
    end
    return out
end

local function maxDistance(options, fallback)
    local d = fallback or 2.0
    for _, opt in ipairs(options) do
        if opt.distance and opt.distance > d then d = opt.distance end
    end
    return d
end

local zones = {}

function Target.AddBoxZone(id, data)
    local options = data.options or {}
    local dist = maxDistance(options, data.distance)
    local size = data.size or vec3(1.5, 1.5, 2.0)
    local handle

    if Target.Name == 'ox_target' then
        handle = exports.ox_target:addBoxZone({
            name = id,
            coords = data.coords,
            size = size,
            rotation = data.rotation or 0.0,
            debug = data.debug,
            options = toOx(options),
        })
    elseif Target.Name == 'qb-target' then
        exports['qb-target']:AddBoxZone(id, data.coords, size.x, size.y, {
            name = id,
            heading = data.rotation or 0.0,
            debugPoly = data.debug,
            minZ = data.coords.z - size.z / 2,
            maxZ = data.coords.z + size.z / 2,
        }, { options = toQb(options), distance = dist })
        handle = id
    elseif Target.Name == 'interact' then
        handle = exports.interact:AddInteraction({
            id = id,
            name = id,
            coords = data.coords,
            distance = dist + 3.0,
            interactDst = dist,
            options = toInteract(options),
        })
    end

    zones[id] = handle
    return id
end

function Target.RemoveZone(id)
    local handle = zones[id]
    if handle == nil then return end
    zones[id] = nil

    if Target.Name == 'ox_target' then
        exports.ox_target:removeZone(handle)
    elseif Target.Name == 'qb-target' then
        exports['qb-target']:RemoveZone(handle)
    elseif Target.Name == 'interact' then
        exports.interact:RemoveInteraction(handle)
    end
end

function Target.AddLocalEntity(entity, data)
    local options = data.options or {}
    local dist = maxDistance(options, data.distance)

    if Target.Name == 'ox_target' then
        exports.ox_target:addLocalEntity(entity, toOx(options))
    elseif Target.Name == 'qb-target' then
        exports['qb-target']:AddTargetEntity(entity, { options = toQb(options), distance = dist })
    elseif Target.Name == 'interact' then
        return exports.interact:AddLocalEntityInteraction({
            entity = entity,
            offset = data.offset or vec3(0.0, 0.0, 0.0),
            distance = dist + 3.0,
            interactDst = dist,
            options = toInteract(options),
        })
    end
end

function Target.RemoveLocalEntity(entity, names)
    if Target.Name == 'ox_target' then
        exports.ox_target:removeLocalEntity(entity, names)
    elseif Target.Name == 'qb-target' then
        exports['qb-target']:RemoveTargetEntity(entity, names)
    elseif Target.Name == 'interact' then
        exports.interact:RemoveInteractionByEntity(entity)
    end
end

function Target.AddModel(models, data)
    local options = data.options or {}
    local dist = maxDistance(options, data.distance)
    if type(models) ~= 'table' then models = { models } end

    if Target.Name == 'ox_target' then
        exports.ox_target:addModel(models, toOx(options))
    elseif Target.Name == 'qb-target' then
        exports['qb-target']:AddTargetModel(models, { options = toQb(options), distance = dist })
    elseif Target.Name == 'interact' then
        local modelData = {}
        for i, model in ipairs(models) do
            modelData[i] = { model = model, offset = data.offset or vec3(0.0, 0.0, 0.0) }
        end
        return exports.interact:AddModelInteraction({
            modelData = modelData,
            distance = dist + 3.0,
            interactDst = dist,
            options = toInteract(options),
        })
    end
end

local globals = {}

local function addGlobal(kind, data)
    local options = data.options or {}
    local dist = maxDistance(options, data.distance)
    local handle

    if Target.Name == 'ox_target' then
        local list = toOx(options)
        if kind == 'player' then exports.ox_target:addGlobalPlayer(list) else exports.ox_target:addGlobalVehicle(list) end
        local names = {}
        for i, opt in ipairs(list) do names[i] = opt.name end
        handle = names
    elseif Target.Name == 'qb-target' then
        local payload = { options = toQb(options), distance = dist }
        if kind == 'player' then exports['qb-target']:AddGlobalPlayer(payload) else exports['qb-target']:AddGlobalVehicle(payload) end
        local labels = {}
        for i, opt in ipairs(options) do labels[i] = opt.label end
        handle = labels
    elseif Target.Name == 'interact' then
        local payload = { distance = dist + 3.0, interactDst = dist, offset = data.offset, bone = data.bone, options = toInteract(options) }
        if kind == 'player' then
            handle = exports.interact:AddGlobalPlayerInteraction(payload)
        else
            handle = exports.interact:AddGlobalVehicleInteraction(payload)
        end
    end

    globals[#globals + 1] = { kind = kind, handle = handle }
    return #globals
end

function Target.AddGlobalPlayer(data)
    return addGlobal('player', data)
end

function Target.AddGlobalVehicle(data)
    return addGlobal('vehicle', data)
end

function Target.RemoveGlobal(id)
    local entry = globals[id]
    if not entry then return end
    globals[id] = nil
    if Target.Name == 'ox_target' then
        if entry.kind == 'player' then exports.ox_target:removeGlobalPlayer(entry.handle) else exports.ox_target:removeGlobalVehicle(entry.handle) end
    elseif Target.Name == 'qb-target' then
        if entry.kind == 'player' then exports['qb-target']:RemoveGlobalPlayer(entry.handle) else exports['qb-target']:RemoveGlobalVehicle(entry.handle) end
    elseif Target.Name == 'interact' and entry.handle then
        exports.interact:RemoveInteraction(entry.handle)
    end
end

function Target.RemoveModel(models, names, handle)
    if type(models) ~= 'table' then models = { models } end

    if Target.Name == 'ox_target' then
        exports.ox_target:removeModel(models, names)
    elseif Target.Name == 'qb-target' then
        exports['qb-target']:RemoveTargetModel(models, names)
    elseif Target.Name == 'interact' and handle then
        exports.interact:RemoveInteraction(handle)
    end
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for id in pairs(zones) do Target.RemoveZone(id) end
end)
