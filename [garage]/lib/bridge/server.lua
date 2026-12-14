local fw = Bridge.Framework
local isQB = Bridge.IsQB
local useOx = Bridge.Inventory == 'ox'

local function core() return Bridge.Core() end

function Bridge.GetPlayer(src)
    src = tonumber(src)
    if not src then return nil end

    if fw == 'qbx' then
        return exports.qbx_core:GetPlayer(src)
    elseif fw == 'qb' then
        return core().Functions.GetPlayer(src)
    elseif fw == 'esx' then
        return core().GetPlayerFromId(src)
    end
end

function Bridge.GetPlayerByIdentifier(identifier)
    if not identifier then return nil end

    if fw == 'qbx' then
        return exports.qbx_core:GetPlayerByCitizenId(identifier)
    elseif fw == 'qb' then
        return core().Functions.GetPlayerByCitizenId(identifier)
    elseif fw == 'esx' then
        return core().GetPlayerFromIdentifier(identifier)
    end
end

function Bridge.GetSource(player)
    if not player then return nil end
    if fw == 'esx' then return player.source end
    return player.PlayerData and player.PlayerData.source
end

function Bridge.GetPlayers()
    local list = {}

    if fw == 'esx' then
        for _, xPlayer in pairs(core().GetExtendedPlayers()) do
            list[#list + 1] = xPlayer.source
        end
    elseif fw == 'qbx' then
        for src in pairs(exports.qbx_core:GetQBPlayers()) do
            list[#list + 1] = src
        end
    elseif fw == 'qb' then
        for _, src in pairs(core().Functions.GetPlayers()) do
            list[#list + 1] = src
        end
    else
        for _, id in ipairs(GetPlayers()) do
            list[#list + 1] = tonumber(id)
        end
    end

    return list
end

function Bridge.GetIdentifier(src)
    local player = Bridge.GetPlayer(src)
    if not player then return nil end
    if fw == 'esx' then return player.identifier end
    return player.PlayerData.citizenid
end

function Bridge.GetCharInfo(src)
    local player = Bridge.GetPlayer(src)
    if not player then return nil end

    if fw == 'esx' then
        return {
            firstname = player.get('firstName') or '',
            lastname = player.get('lastName') or '',
            dob = player.get('dateofbirth'),
            gender = player.get('sex'),
            phone = player.get('phoneNumber'),
        }
    end

    local info = player.PlayerData.charinfo or {}
    return {
        firstname = info.firstname or '',
        lastname = info.lastname or '',
        dob = info.birthdate,
        gender = info.gender,
        phone = info.phone,
    }
end

function Bridge.GetName(src)
    local info = Bridge.GetCharInfo(src)
    if info and (info.firstname ~= '' or info.lastname ~= '') then
        return ('%s %s'):format(info.firstname, info.lastname)
    end

    local player = fw == 'esx' and Bridge.GetPlayer(src)
    if player and player.getName then return player.getName() end

    return GetPlayerName(src) or 'Unknown'
end

function Bridge.GetJob(src)
    local player = Bridge.GetPlayer(src)
    if not player then return nil end
    return Bridge.NormalizeJob(fw == 'esx' and player.job or player.PlayerData.job)
end

function Bridge.GetGang(src)
    local player = Bridge.GetPlayer(src)
    if not player or fw == 'esx' then return nil end
    return Bridge.NormalizeGang(player.PlayerData.gang)
end

function Bridge.HasJob(src, jobs, minGrade)
    local job = Bridge.GetJob(src)
    if not job then return false end

    if type(jobs) == 'string' then
        return job.name == jobs and job.grade >= (minGrade or 0)
    end

    for name, grade in pairs(jobs) do
        if type(name) == 'number' then name, grade = grade, 0 end
        if job.name == name and job.grade >= (grade or 0) then return true end
    end

    return false
end

function Bridge.SetJob(src, job, grade)
    local player = Bridge.GetPlayer(src)
    if not player then return false end
    grade = tonumber(grade) or 0

    if fw == 'esx' then
        if not core().DoesJobExist(job, grade) then return false end
        player.setJob(job, grade)
        return true
    elseif fw == 'qbx' then
        return exports.qbx_core:SetJob(player.PlayerData.citizenid, job, grade) ~= false
    end

    return player.Functions.SetJob(job, grade) and true or false
end

function Bridge.SetGang(src, gang, grade)
    local player = Bridge.GetPlayer(src)
    if not player or fw == 'esx' then return false end
    grade = tonumber(grade) or 0

    if fw == 'qbx' then
        return exports.qbx_core:SetGang(player.PlayerData.citizenid, gang, grade) ~= false
    end

    return player.Functions.SetGang(gang, grade) and true or false
end

function Bridge.SetDuty(src, state)
    local player = Bridge.GetPlayer(src)
    if not player then return nil end

    if fw == 'esx' then
        if player.setJob and player.job.onDuty ~= nil then
            if state == nil then state = not player.job.onDuty end
            player.setJob(player.job.name, player.job.grade, state)
            return state
        end
        return nil
    end

    if state == nil then state = not player.PlayerData.job.onduty end
    player.Functions.SetJobDuty(state)
    TriggerEvent('QBCore:Server:SetDuty', src, state)
    TriggerClientEvent('QBCore:Client:SetDuty', src, state)
    return state
end

function Bridge.GetMetadata(src, key)
    local player = Bridge.GetPlayer(src)
    if not player then return nil end
    if fw == 'esx' then return player.getMeta and player.getMeta(key) end
    local meta = player.PlayerData.metadata or {}
    if key then return meta[key] end
    return meta
end

function Bridge.SetMetadata(src, key, value)
    local player = Bridge.GetPlayer(src)
    if not player then return false end
    if fw == 'esx' then
        if not player.setMeta then return false end
        player.setMeta(key, value)
        return true
    end
    player.Functions.SetMetaData(key, value)
    return true
end

function Bridge.GetMoney(src, account)
    local player = Bridge.GetPlayer(src)
    if not player then return 0 end
    account = Bridge.Account(account or 'cash')

    if fw == 'esx' then
        local acc = player.getAccount(account)
        return acc and acc.money or 0
    end

    return player.PlayerData.money[account] or 0
end

local function finite(value)
    local number = tonumber(value)
    if not number or number ~= number or number == math.huge or number == -math.huge then return nil end
    return number
end

function Bridge.SaveMoney(src)
    local player = Bridge.GetPlayer(src)
    if not player then return end
    local ok, err = pcall(function()
        if fw == 'esx' then
            local accounts = {}
            for _, acc in pairs(player.getAccounts() or {}) do
                if acc.name then accounts[acc.name] = acc.money end
            end
            exports.oxmysql:update_async('UPDATE users SET accounts = ? WHERE identifier = ?', { json.encode(accounts), player.identifier })
        else
            exports.oxmysql:update_async('UPDATE players SET money = ? WHERE citizenid = ?', { json.encode(player.PlayerData.money), player.PlayerData.citizenid })
        end
    end)
    if not ok then print(('^1[%s] could not save money for %s: %s^0'):format(GetCurrentResourceName(), src, tostring(err))) end
end

function Bridge.AddMoney(src, account, amount, reason)
    local player = Bridge.GetPlayer(src)
    amount = math.floor(finite(amount) or 0)
    if not player or amount <= 0 then return false end
    account = Bridge.Account(account or 'cash')

    local ok
    if fw == 'esx' then
        if not player.getAccount(account) then return false end
        player.addAccountMoney(account, amount, reason)
        ok = true
    else
        ok = player.Functions.AddMoney(account, amount, reason) and true or false
    end

    if ok then Bridge.SaveMoney(src) end
    return ok
end

function Bridge.RemoveMoney(src, account, amount, reason)
    local player = Bridge.GetPlayer(src)
    amount = math.floor(finite(amount) or 0)
    if not player or amount <= 0 then return false end
    account = Bridge.Account(account or 'cash')

    local ok
    if fw == 'esx' then
        local acc = player.getAccount(account)
        if not acc or acc.money < amount then return false end
        player.removeAccountMoney(account, amount, reason)
        ok = true
    else
        if (player.PlayerData.money[account] or 0) < amount then return false end
        ok = player.Functions.RemoveMoney(account, amount, reason) and true or false
    end

    if ok then Bridge.SaveMoney(src) end
    return ok
end

function Bridge.AddItem(src, item, count, metadata, slot)
    count = tonumber(count) or 1
    if useOx then
        return exports.ox_inventory:AddItem(src, item, count, metadata, slot) == true
    end

    local player = Bridge.GetPlayer(src)
    if not player then return false end

    if fw == 'esx' then
        if player.canCarryItem and not player.canCarryItem(item, count) then return false end
        player.addInventoryItem(item, count, metadata, slot)
        return true
    end

    local ok = player.Functions.AddItem(item, count, slot, metadata)
    if ok and isQB and core() then
        TriggerClientEvent('inventory:client:ItemBox', src, core().Shared.Items[item], 'add', count)
    end
    return ok and true or false
end

function Bridge.RemoveItem(src, item, count, metadata, slot)
    count = tonumber(count) or 1
    if useOx then
        return exports.ox_inventory:RemoveItem(src, item, count, metadata, slot) == true
    end

    local player = Bridge.GetPlayer(src)
    if not player then return false end

    if fw == 'esx' then
        local inv = player.getInventoryItem(item)
        if not inv or inv.count < count then return false end
        player.removeInventoryItem(item, count, metadata, slot)
        return true
    end

    local ok = player.Functions.RemoveItem(item, count, slot)
    if ok and isQB and core() then
        TriggerClientEvent('inventory:client:ItemBox', src, core().Shared.Items[item], 'remove', count)
    end
    return ok and true or false
end

function Bridge.GetItemCount(src, item, metadata)
    if useOx then
        return exports.ox_inventory:GetItemCount(src, item, metadata) or 0
    end

    local player = Bridge.GetPlayer(src)
    if not player then return 0 end

    if fw == 'esx' then
        local inv = player.getInventoryItem(item)
        return inv and inv.count or 0
    end

    local total = 0
    for _, entry in pairs(player.PlayerData.items or {}) do
        if entry.name == item then total = total + (entry.amount or entry.count or 0) end
    end
    return total
end

function Bridge.CanCarryItem(src, item, count)
    count = tonumber(count) or 1
    if useOx then
        return exports.ox_inventory:CanCarryItem(src, item, count) == true
    end

    local player = Bridge.GetPlayer(src)
    if not player then return false end

    if fw == 'esx' then
        return not player.canCarryItem or player.canCarryItem(item, count)
    end

    if Bridge.IsActive('qb-inventory') then
        local ok, res = pcall(function() return exports['qb-inventory']:CanAddItem(src, item, count) end)
        if ok then return res == true end
    end
    return true
end

function Bridge.ClearInventory(src, keep)
    if useOx then
        exports.ox_inventory:ClearInventory(src, keep)
        return true
    end

    local player = Bridge.GetPlayer(src)
    if not player then return false end

    if fw == 'esx' then
        for _, entry in pairs(player.getInventory()) do
            if entry.count > 0 then player.setInventoryItem(entry.name, 0) end
        end
        return true
    end

    if Bridge.IsActive('qb-inventory') then
        local ok = pcall(function() exports['qb-inventory']:ClearInventory(src, keep) end)
        if ok then return true end
    end

    player.Functions.ClearInventory(keep)
    return true
end

function Bridge.ClearInventoryOffline(identifier)
    local cfg = GTADEVLib and GTADEVLib.Tables[fw] or (fw == 'esx'
        and { table = 'users', column = 'inventory', idColumn = 'identifier' }
        or { table = 'players', column = 'inventory', idColumn = 'citizenid' })

    local query = ('UPDATE `%s` SET `%s` = ? WHERE `%s` = ?'):format(cfg.table, cfg.column, cfg.idColumn)
    return (exports.oxmysql:update_async(query, { '[]', identifier }) or 0) > 0
end

local itemCache

function Bridge.GetItemList()
    if itemCache then return itemCache end

    local list = {}

    if useOx then
        for name, data in pairs(exports.ox_inventory:Items()) do
            list[name] = { name = name, label = data.label or name, weight = data.weight or 0 }
        end
    elseif fw == 'esx' then
        for name, data in pairs(core().Items or {}) do
            list[name] = { name = name, label = data.label or name, weight = data.weight or 0 }
        end
    elseif core() then
        for name, data in pairs(core().Shared.Items or {}) do
            local key = data.name or name
            list[key] = { name = key, label = data.label or key, weight = data.weight or 0 }
        end
    end

    itemCache = list
    return list
end

function Bridge.GetItemLabel(item)
    local data = Bridge.GetItemList()[item]
    return data and data.label or item
end

function Bridge.GetJobs()
    if fw == 'qbx' then return exports.qbx_core:GetJobs() or {} end
    if fw == 'qb' then return core().Shared.Jobs or {} end
    if fw == 'esx' then return core().GetJobs and core().GetJobs() or core().Jobs or {} end
    return {}
end

function Bridge.GetGangs()
    if fw == 'qbx' then return exports.qbx_core:GetGangs() or {} end
    if fw == 'qb' then return core().Shared.Gangs or {} end
    return {}
end

function Bridge.GetVehicles()
    if fw == 'qbx' then return exports.qbx_core:GetVehiclesByName() or {} end
    if fw == 'qb' then return core().Shared.Vehicles or {} end
    return {}
end

local RANK = { user = 0, mod = 1, moderator = 1, admin = 2, god = 3, superadmin = 3, owner = 3 }
local LEVELS = { 'mod', 'admin', 'god' }

local function aceAllowed(src, level)
    local need = RANK[level] or RANK.admin
    for i = need, #LEVELS do
        local l = LEVELS[i]
        if IsPlayerAceAllowed(src, l)
            or IsPlayerAceAllowed(src, 'group.' .. l)
            or IsPlayerAceAllowed(src, 'qbcore.' .. l) then
            return true
        end
    end
    return need <= RANK.admin and IsPlayerAceAllowed(src, 'group.superadmin')
end

function Bridge.HasPermission(src, level)
    src = tonumber(src)
    if not src then return false end
    if src == 0 then return true end
    level = level or 'admin'

    if fw == 'esx' then
        local player = Bridge.GetPlayer(src)
        if player and (RANK[player.getGroup()] or 0) >= (RANK[level] or RANK.admin) then
            return true
        end
    elseif fw == 'qb' then
        local need = RANK[level] or RANK.admin
        for i = need, #LEVELS do
            if core().Functions.HasPermission(src, LEVELS[i]) then return true end
        end
    end

    return aceAllowed(src, level)
end

function Bridge.SetGroup(src, group)
    local player = Bridge.GetPlayer(src)
    if not player then return false end

    if fw == 'esx' then
        player.setGroup(group == 'god' and 'superadmin' or group)
        return true
    elseif fw == 'qb' then
        core().Functions.RemovePermission(src)
        if group ~= 'user' then core().Functions.AddPermission(src, group) end
        return true
    elseif fw == 'qbx' then
        local license = GetPlayerIdentifierByType(src, 'license2') or GetPlayerIdentifierByType(src, 'license')
        if not license then return false end
        for _, l in ipairs(LEVELS) do
            ExecuteCommand(('remove_principal identifier.%s group.%s'):format(license, l))
        end
        if group ~= 'user' then
            ExecuteCommand(('add_principal identifier.%s group.%s'):format(license, group))
        end
        return true
    end

    return false
end

function Bridge.Notify(src, message, kind, duration)
    if Bridge.IsActive('notify') then
        TriggerClientEvent('notify:notify', src, message, kind, duration)
    elseif Bridge.IsActive('ox_lib') then
        TriggerClientEvent('ox_lib:notify', src, { description = message, type = kind, duration = duration })
    elseif fw == 'esx' then
        TriggerClientEvent('esx:showNotification', src, message, kind, duration)
    else
        TriggerClientEvent('QBCore:Notify', src, message, kind, duration)
    end
end
