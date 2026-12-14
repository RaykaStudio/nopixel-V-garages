local framework
local esxItems

local function detect()
    if framework ~= nil then return framework end

    if GetResourceState('qbx_core') == 'started' then
        framework = 'qbx'
    elseif GetResourceState('qb-core') == 'started' then
        framework = 'qb'
    elseif GetResourceState('es_extended') == 'started' then
        framework = 'esx'
    else
        framework = false
    end

    return framework
end

local function debugPrint(msg)
    if GTADEVLib.Debug then print(('^3[lib]^7 %s'):format(msg)) end
end

local function qbItem(name)
    if GetResourceState('ox_inventory') == 'started' then
        local item = exports.ox_inventory:Items(name)
        if item then return { name = name, label = item.label, weight = item.weight or 0, type = 'item', image = name .. '.png' } end
    end

    if framework == 'qb' then
        local items = exports['qb-core']:GetCoreObject().Shared.Items
        return items[name]
    end
end

local function loadEsxItems()
    if esxItems then return esxItems end
    esxItems = {}

    local rows = MySQL.query.await(('SELECT `name`, `label`, `weight` FROM `%s`'):format(GTADEVLib.EsxItemsTable)) or {}
    for _, row in ipairs(rows) do
        esxItems[row.name] = {
            name = row.name,
            label = row.label or row.name,
            weight = tonumber(row.weight) or 0,
            type = 'item',
            image = row.name .. '.png',
            unique = false,
            useable = true,
            shouldClose = true,
            description = '',
        }
    end

    return esxItems
end

local function itemDefinition(name)
    if framework == 'esx' then return loadEsxItems()[name] end
    return qbItem(name)
end

local function decode(raw)
    if raw == nil or raw == '' then return {} end
    if type(raw) == 'table' then return raw end
    local ok, decoded = pcall(json.decode, raw)
    return ok and type(decoded) == 'table' and decoded or {}
end

local function build(saved)
    local items = {}

    for _, entry in pairs(saved) do
        local name = entry and entry.name and tostring(entry.name):lower()
        local slot = entry and tonumber(entry.slot)
        local amount = entry and tonumber(entry.amount or entry.count) or 0

        if name and slot and amount > 0 then
            local def = itemDefinition(name)
            if def then
                local item = {}
                for k, v in pairs(def) do item[k] = v end
                item.name = def.name or name
                item.amount = amount
                item.info = type(entry.info or entry.metadata) == 'table' and (entry.info or entry.metadata) or {}
                item.type = entry.type or def.type or 'item'
                item.slot = slot
                items[slot] = item
            else
                debugPrint(('item "%s" (slot %s) no longer exists, skipped'):format(name, slot))
            end
        end
    end

    return items
end

local function LoadInventoryData(cb, _, identifier)
    local items = {}

    if identifier and detect() then
        local cfg = GTADEVLib.Tables[framework]
        local query = ('SELECT `%s` FROM `%s` WHERE `%s` = ? LIMIT 1'):format(cfg.column, cfg.table, cfg.idColumn)
        items = build(decode(MySQL.scalar.await(query, { identifier })))
    else
        debugPrint('framework or identifier not found, returning an empty inventory')
    end

    if cb then cb(items) end
    return items
end

exports('LoadInventoryData', LoadInventoryData)
