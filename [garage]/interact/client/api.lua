local log = require 'config.logger'
local utils = require 'client.helpers'
local settings = require 'config.settings'

local api = {}
local interactions = {}
local nextId = 0

local ENTITIES, NETWORKED, BONES, MODELS = {}, {}, {}, {}
local modelRegistrations = {}
local globalPlayers, globalVehicles = {}, {}

local ZERO = vec3(0.0, 0.0, 0.0)
local table_sort = table.sort

local function allocate()
    nextId += 1
    return nextId
end

local function copy(list)
    local out = {}
    for i = 1, #(list or {}) do out[i] = list[i] end
    return out
end

local function matchGroup(job, gang, name, grade)
    grade = grade or 0
    return (job and job.name == name and job.grade >= grade) or (gang and gang.name == name and gang.grade >= grade)
end

function api.inGroups(groups)
    if not groups then return true end

    local job, gang = Bridge.GetJob(), Bridge.GetGang()

    if type(groups) == 'string' then return matchGroup(job, gang, groups) end

    for key, value in pairs(groups) do
        if type(key) == 'number' then
            if matchGroup(job, gang, value) then return true end
        elseif matchGroup(job, gang, key, value) then
            return true
        end
    end

    return false
end

local function validEntity(entity, options)
    if type(entity) ~= 'number' then
        log:error('Entity must be a number')
        return false
    end

    if not DoesEntityExist(entity) then
        log:error('Entity %s does not exist', entity)
        return false
    end

    if not options then
        log:error('Options are required to add an interaction')
        return false
    end

    return true
end

local function mergeOptions(target, options)
    for _, option in ipairs(options or {}) do
        local replaced = false

        if option.name then
            for i = 1, #target do
                if target[i].name == option.name then
                    target[i] = option
                    replaced = true
                    break
                end
            end
        end

        if not replaced then target[#target + 1] = option end
    end
end

local function mergeInto(entry, data)
    mergeOptions(entry.options, data.options)
    if data.distance and data.distance > entry.distance then entry.distance = data.distance end
    if data.interactDst and data.interactDst > entry.interactDst then entry.interactDst = data.interactDst end
    if data.offset then entry.offset = data.offset end
    if data.groups then entry.groups = data.groups end
end

local function register(cacheTable, key, fields, data, resource)
    local existing = cacheTable and cacheTable[key]

    if existing and interactions[existing.id] then
        mergeInto(existing, data)
        return existing.id
    end

    local id = allocate()
    fields.id = id
    fields.name = data.name or ('interaction:%s'):format(id)
    fields.options = copy(data.options)
    fields.interactDst = data.interactDst or 1.0
    fields.groups = data.groups
    fields.resource = resource
    fields.cache = cacheTable
    fields.cacheKey = key

    interactions[id] = fields
    if cacheTable then cacheTable[key] = fields end

    return id
end

function api.addInteraction(data)
    if not data.coords then return log:error('Coords are required to add an interaction') end
    if not data.options then return log:error('Options are required to add an interaction') end

    return register(nil, nil, {
        coords = vec3(data.coords.x, data.coords.y, data.coords.z),
        distance = data.distance or 8.0,
    }, data, GetInvokingResource())
end
exports('AddInteraction', api.addInteraction)

function api.addLocalEntityInteraction(data)
    local entity = data.entity
    if not validEntity(entity, data.options) then return end

    return register(ENTITIES, entity, {
        entity = entity,
        distance = data.distance or 8.0,
        offset = data.offset or ZERO,
    }, data, GetInvokingResource())
end
exports('AddLocalEntityInteraction', api.addLocalEntityInteraction)

function api.addEntityInteraction(data)
    local netId = data.netId
    local entity

    if type(netId) == 'number' and NetworkDoesNetworkIdExist(netId) then
        entity = utils.getEntity(netId)
    elseif type(netId) == 'number' then
        entity = netId
    end

    if not validEntity(entity, data.options) then return end

    if not NetworkGetEntityIsNetworked(entity) then
        data.entity = entity
        return api.addLocalEntityInteraction(data)
    end

    return register(NETWORKED, utils.getNet(entity), {
        entity = entity,
        distance = data.distance or 10.0,
        offset = data.offset or ZERO,
    }, data, GetInvokingResource())
end
exports('AddEntityInteraction', api.addEntityInteraction)

local function addBone(data, resource)
    return register(BONES, ('%s:%s'):format(data.entity, data.bone), {
        entity = data.entity,
        bone = data.bone,
        distance = data.distance or 10.0,
        offset = data.offset or ZERO,
    }, data, resource)
end

function api.addEntityBoneInteraction(data)
    if not data.entity then return log:error('Entity is required to add an interaction') end
    if not data.bone then return log:error('Bone is required to add an interaction') end
    if not data.options then return log:error('Options are required to add an interaction') end

    return addBone(data, GetInvokingResource())
end
exports('AddEntityBoneInteraction', api.addEntityBoneInteraction)

function api.addModelInteraction(data)
    if not data.options then return log:error('Options are required to add an interaction') end

    local id = allocate()
    local registration = { models = {}, options = copy(data.options), resource = GetInvokingResource() }

    for _, modelData in ipairs(data.modelData or {}) do
        local model = type(modelData.model) == 'number' and modelData.model or joaat(modelData.model)

        if IsModelValid(model) then
            local min, max = GetModelDimensions(model)
            local width = (max - min).x
            local distance = (data.distance or 8.0) + width / 4
            local interactDst = (data.interactDst or 1.0) + width / 8
            local entry = MODELS[model]

            if not entry then
                entry = { model = model, options = {}, distance = distance, interactDst = interactDst, offset = modelData.offset or ZERO }
                MODELS[model] = entry
            else
                if distance > entry.distance then entry.distance = distance end
                if interactDst > entry.interactDst then entry.interactDst = interactDst end
                if modelData.offset then entry.offset = modelData.offset end
            end

            for _, option in ipairs(registration.options) do
                option.groups = option.groups or data.groups
                entry.options[#entry.options + 1] = option
            end

            registration.models[#registration.models + 1] = model
        else
            log:error('Model %s is not valid', modelData.model)
        end
    end

    modelRegistrations[id] = registration
    return id
end
exports('AddModelInteraction', api.addModelInteraction)

local function removeModelRegistration(id)
    local registration = modelRegistrations[id]
    if not registration then return false end
    modelRegistrations[id] = nil

    local owned = {}
    for _, option in ipairs(registration.options) do owned[option] = true end

    for _, model in ipairs(registration.models) do
        local entry = MODELS[model]
        if entry then
            for i = #entry.options, 1, -1 do
                if owned[entry.options[i]] then table.remove(entry.options, i) end
            end
            if #entry.options == 0 then MODELS[model] = nil end
        end
    end

    return true
end

local function addGlobal(store, data)
    if not data.options then return log:error('Options are required to add an interaction') end
    local id = allocate()
    store[id] = {
        options = copy(data.options),
        distance = data.distance or 4.0,
        interactDst = data.interactDst or 1.5,
        offset = data.offset or ZERO,
        bone = data.bone,
        groups = data.groups,
        resource = GetInvokingResource(),
    }
    return id
end

function api.addGlobalPlayerInteraction(data)
    return addGlobal(globalPlayers, data)
end
exports('AddGlobalPlayerInteraction', api.addGlobalPlayerInteraction)

function api.addGlobalVehicleInteraction(data)
    return addGlobal(globalVehicles, data)
end
exports('AddGlobalVehicleInteraction', api.addGlobalVehicleInteraction)

function api.removeInteraction(id)
    if removeModelRegistration(id) then return end
    if globalPlayers[id] then globalPlayers[id] = nil return end
    if globalVehicles[id] then globalVehicles[id] = nil return end

    local entry = interactions[id]
    if not entry then return end

    interactions[id] = nil
    if entry.cache and entry.cache[entry.cacheKey] == entry then
        entry.cache[entry.cacheKey] = nil
    end

    log:debug('Removed interaction %s', id)
end
exports('RemoveInteraction', api.removeInteraction)

function api.removeInteractionByEntity(entity)
    for id, entry in pairs(interactions) do
        if entry.entity == entity then api.removeInteraction(id) end
    end
end
exports('RemoveInteractionByEntity', api.removeInteractionByEntity)

function api.removeInteractionOption(id, name)
    local entry = interactions[id]
    if not entry then return log:error('Interaction with id: ( %s ) does not exist', id) end
    if not name then return api.removeInteraction(id) end

    local options = entry.options
    for i = #options, 1, -1 do
        if options[i].name == name then table.remove(options, i) end
    end

    if #options == 0 then api.removeInteraction(id) end
end
exports('RemoveInteractionOption', api.removeInteractionOption)

function api.updateInteraction(id, options)
    if not options then return log:error('Options are required to update an interaction') end

    local entry = interactions[id]
    if not entry then return log:error('Interaction with id: ( %s ) does not exist', id) end

    entry.options = copy(options)
end
exports('UpdateInteraction', api.updateInteraction)

local vehicleBones = settings.vehicleBoneDefaults
local resourceName = GetCurrentResourceName()

function api.getNearbyInteractions()
    local list, amount = {}, 0
    local playerCoords = GetEntityCoords(cache.ped)

    if vehicleBones.enabled then
        local vehicles = lib.getNearbyVehicles(playerCoords, settings.nearbyVehicleDistance, false)
        for i = 1, #vehicles do
            local vehicle = vehicles[i].vehicle
            for bone, def in pairs(vehicleBones.bones) do
                if not BONES[('%s:%s'):format(vehicle, bone)] and GetEntityBoneIndexByName(vehicle, bone) ~= -1 then
                    addBone({
                        entity = vehicle,
                        bone = bone,
                        options = def.options,
                        distance = def.distance,
                        interactDst = def.interactDst,
                        offset = def.offset,
                    }, resourceName)
                end
            end
        end
    end

    for id, entry in pairs(interactions) do
        if entry.entity and not DoesEntityExist(entry.entity) then
            api.removeInteraction(id)
        elseif #entry.options > 0 and api.inGroups(entry.groups) then
            local coords = entry.coords or utils.getCoordsFromInteract(entry)
            local distance = #(coords - playerCoords)
            if distance <= entry.distance then
                amount += 1
                entry.curDist = distance
                list[amount] = entry
            end
        end
    end

    local function addGlobals(store, entity)
        local merged
        for _, g in pairs(store) do
            if api.inGroups(g.groups) then
                local coords = g.bone and GetEntityBonePosition_2(entity, GetEntityBoneIndexByName(entity, g.bone))
                    or GetOffsetFromEntityInWorldCoords(entity, g.offset.x, g.offset.y, g.offset.z)
                local distance = #(coords - playerCoords)
                if distance <= g.distance then
                    if not merged then
                        merged = { entity = entity, coords = coords, options = {}, distance = g.distance, interactDst = g.interactDst, curDist = distance }
                        amount += 1
                        list[amount] = merged
                    end
                    if g.interactDst > merged.interactDst then merged.interactDst = g.interactDst end
                    for _, option in ipairs(g.options) do merged.options[#merged.options + 1] = option end
                end
            end
        end
    end

    if next(globalPlayers) then
        for _, player in ipairs(lib.getNearbyPlayers(playerCoords, settings.nearbyPlayerDistance or 6.0, false)) do
            addGlobals(globalPlayers, player.ped)
        end
    end

    if next(globalVehicles) then
        for _, vehicle in ipairs(lib.getNearbyVehicles(playerCoords, settings.nearbyVehicleDistance + 2.0, true)) do
            addGlobals(globalVehicles, vehicle.vehicle)
        end
    end

    if next(MODELS) then
        local objects = lib.getNearbyObjects(playerCoords, settings.nearbyObjectDistance)
        for i = 1, #objects do
            local object = objects[i]
            local entry = MODELS[GetEntityModel(object.object)]

            if entry then
                local distance = #(object.coords - playerCoords)
                if distance <= entry.distance then
                    amount += 1
                    list[amount] = {
                        entity = object.object,
                        model = entry.model,
                        offset = entry.offset,
                        options = entry.options,
                        distance = entry.distance,
                        interactDst = entry.interactDst,
                        curDist = distance,
                    }
                end
            end
        end
    end

    if amount > 1 then
        table_sort(list, function(a, b) return a.curDist < b.curDist end)
    end

    return list
end

function api.disable(state)
    LocalPlayer.state:set('interactionsDisabled', state == true, false)
end
exports('Disable', api.disable)

AddEventHandler('onClientResourceStop', function(resource)
    for id, entry in pairs(interactions) do
        if entry.resource == resource then api.removeInteraction(id) end
    end

    for id, registration in pairs(modelRegistrations) do
        if registration.resource == resource then removeModelRegistration(id) end
    end

    for id, g in pairs(globalPlayers) do
        if g.resource == resource then globalPlayers[id] = nil end
    end

    for id, g in pairs(globalVehicles) do
        if g.resource == resource then globalVehicles[id] = nil end
    end
end)

return api
