local fw = Bridge.Framework
local listeners = { loaded = {}, unloaded = {}, job = {}, gang = {}, metadata = {}, data = {} }
local loggedIn = false
local raw = {}

local function emit(kind, ...)
    local list = listeners[kind]
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok then print(('^1[%s] bridge listener "%s" failed: %s^0'):format(GetCurrentResourceName(), kind, err)) end
    end
end

function Bridge.On(kind, cb)
    local list = listeners[kind]
    if not list then error(('unknown bridge event "%s"'):format(tostring(kind)), 2) end
    list[#list + 1] = cb
    if kind == 'loaded' and loggedIn then CreateThread(function() cb(Bridge.GetPlayerData()) end) end
end

local function fetchRaw()
    if fw == 'qbx' then
        return exports.qbx_core:GetPlayerData() or {}
    elseif fw == 'qb' then
        return Bridge.Core().Functions.GetPlayerData() or {}
    elseif fw == 'esx' then
        return Bridge.Core().GetPlayerData() or {}
    end
    return {}
end

local function normalize(data)
    if fw == 'esx' then
        return {
            identifier = data.identifier,
            firstname = data.firstName or '',
            lastname = data.lastName or '',
            job = Bridge.NormalizeJob(data.job),
            gang = nil,
            metadata = data.metadata or {},
            money = data.accounts,
            raw = data,
        }
    end

    local info = data.charinfo or {}
    return {
        identifier = data.citizenid,
        firstname = info.firstname or '',
        lastname = info.lastname or '',
        job = Bridge.NormalizeJob(data.job),
        gang = Bridge.NormalizeGang(data.gang),
        metadata = data.metadata or {},
        money = data.money,
        raw = data,
    }
end

function Bridge.IsLoggedIn()
    return loggedIn
end

function Bridge.GetRawPlayerData()
    return raw
end

function Bridge.GetPlayerData()
    return normalize(raw)
end

function Bridge.GetJob()
    return Bridge.NormalizeJob(raw.job)
end

function Bridge.GetGang()
    return Bridge.NormalizeGang(raw.gang)
end

function Bridge.GetMetadata(key)
    local meta = raw.metadata or {}
    if key then return meta[key] end
    return meta
end

local function setLoaded(data)
    raw = data or fetchRaw()
    if loggedIn then return end
    loggedIn = true
    emit('loaded', Bridge.GetPlayerData())
end

local function setUnloaded()
    if not loggedIn then return end
    loggedIn = false
    raw = {}
    emit('unloaded')
end

local function diff(new)
    local old = raw
    raw = new or {}

    if old.job ~= nil or raw.job ~= nil then
        local a, b = old.job or {}, raw.job or {}
        if a.name ~= b.name or (a.grade and a.grade.level) ~= (b.grade and b.grade.level) or a.onduty ~= b.onduty then
            emit('job', Bridge.NormalizeJob(raw.job))
        end
    end

    if old.gang ~= nil or raw.gang ~= nil then
        local a, b = old.gang or {}, raw.gang or {}
        if a.name ~= b.name or (a.grade and a.grade.level) ~= (b.grade and b.grade.level) then
            emit('gang', Bridge.NormalizeGang(raw.gang))
        end
    end

    if old.metadata ~= raw.metadata then emit('metadata', raw.metadata or {}) end
    emit('data', Bridge.GetPlayerData())
end

if Bridge.IsQB then
    RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() setLoaded() end)
    RegisterNetEvent('QBCore:Client:OnPlayerUnload', setUnloaded)
    RegisterNetEvent('QBCore:Player:SetPlayerData', function(data)
        if loggedIn then diff(data) else raw = data end
    end)
    RegisterNetEvent('QBCore:Client:SetDuty', function(state)
        if raw.job then raw.job.onduty = state end
        emit('job', Bridge.NormalizeJob(raw.job))
    end)
elseif fw == 'esx' then
    RegisterNetEvent('esx:playerLoaded', function(xPlayer) setLoaded(xPlayer) end)
    RegisterNetEvent('esx:onPlayerLogout', setUnloaded)
    RegisterNetEvent('esx:setJob', function(job)
        raw.job = job
        emit('job', Bridge.NormalizeJob(job))
        emit('data', Bridge.GetPlayerData())
    end)
    RegisterNetEvent('esx:setPlayerData', function(key, value)
        raw[key] = value
        if key == 'metadata' then emit('metadata', value) end
        emit('data', Bridge.GetPlayerData())
    end)
end

AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end

    local loaded = false
    if fw == 'qbx' or fw == 'qb' then
        loaded = LocalPlayer.state.isLoggedIn == true
    elseif fw == 'esx' then
        loaded = Bridge.Core().IsPlayerLoaded()
    end

    if loaded then setLoaded(fetchRaw()) end
end)

function Bridge.Notify(message, kind, duration)
    if Bridge.IsActive('notify') then
        exports['notify']:Notify(message, kind, duration)
    elseif Bridge.IsActive('ox_lib') then
        TriggerEvent('ox_lib:notify', { description = message, type = kind, duration = duration })
    elseif fw == 'esx' then
        Bridge.Core().ShowNotification(message, kind, duration)
    elseif Bridge.Core() then
        Bridge.Core().Functions.Notify(message, kind, duration)
    end
end

function Bridge.GetItemCount(item)
    if Bridge.Inventory == 'ox' then
        return exports.ox_inventory:Search('count', item) or 0
    end

    if fw == 'esx' then
        for _, entry in pairs(raw.inventory or {}) do
            if entry.name == item then return entry.count or 0 end
        end
        return 0
    end

    local total = 0
    for _, entry in pairs(raw.items or {}) do
        if entry.name == item then total = total + (entry.amount or entry.count or 0) end
    end
    return total
end

function Bridge.HasItem(item, count)
    return Bridge.GetItemCount(item) >= (count or 1)
end

function Bridge.GetClosestPlayer(maxDistance, coords)
    local ped = PlayerPedId()
    coords = coords or GetEntityCoords(ped)
    maxDistance = maxDistance or 3.0

    local closest, closestDist = nil, maxDistance
    for _, player in ipairs(GetActivePlayers()) do
        local target = GetPlayerPed(player)
        if target ~= ped then
            local dist = #(coords - GetEntityCoords(target))
            if dist < closestDist then
                closest, closestDist = player, dist
            end
        end
    end

    if not closest then return nil end
    return GetPlayerServerId(closest), closestDist, GetPlayerPed(closest)
end

function Bridge.GetPlayersInRadius(radius, coords, includeSelf)
    coords = coords or GetEntityCoords(PlayerPedId())
    local list = {}
    local me = PlayerId()

    for _, player in ipairs(GetActivePlayers()) do
        if includeSelf or player ~= me then
            local ped = GetPlayerPed(player)
            if #(coords - GetEntityCoords(ped)) <= radius then
                list[#list + 1] = { id = GetPlayerServerId(player), ped = ped }
            end
        end
    end

    return list
end

function Bridge.GetClosestVehicle(maxDistance, coords)
    coords = coords or GetEntityCoords(PlayerPedId())
    maxDistance = maxDistance or 5.0

    local closest, closestDist = nil, maxDistance
    for _, vehicle in ipairs(GetGamePool('CVehicle')) do
        local dist = #(coords - GetEntityCoords(vehicle))
        if dist < closestDist then
            closest, closestDist = vehicle, dist
        end
    end

    return closest, closest and closestDist
end

function Bridge.GetPlate(vehicle)
    if not vehicle or vehicle == 0 then return nil end
    return (GetVehicleNumberPlateText(vehicle):gsub('^%s*(.-)%s*$', '%1'))
end
