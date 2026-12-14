Bridge = {}

local function isActive(resource)
    local state = GetResourceState(resource)
    return state == 'started' or state == 'starting'
end

Bridge.IsActive = isActive

local function pick(list)
    for i = 1, #list do
        if isActive(list[i][1]) then return list[i][2] end
    end
end

local forced = GetConvar('gtadev:framework', 'auto')

if forced ~= 'auto' and forced ~= '' then
    Bridge.Framework = forced
else
    Bridge.Framework = pick({
        { 'qbx_core',    'qbx' },
        { 'qb-core',     'qb'  },
        { 'es_extended', 'esx' },
    })
end

Bridge.Inventory = pick({
    { 'ox_inventory',    'ox'    },
    { 'qs-inventory',    'qs'    },
    { 'codem-inventory', 'codem' },
    { 'ps-inventory',    'ps'    },
    { 'lj-inventory',    'lj'    },
    { 'qb-inventory',    'qb'    },
}) or (Bridge.Framework == 'esx' and 'esx' or 'qb')

Bridge.IsQB = Bridge.Framework == 'qb' or Bridge.Framework == 'qbx'

local imagePaths = {
    ox    = 'nui://ox_inventory/web/images/%s.png',
    qs    = 'nui://qs-inventory/html/images/%s.png',
    codem = 'nui://codem-inventory/html/itemimages/%s.png',
    ps    = 'nui://ps-inventory/html/images/%s.png',
    lj    = 'nui://lj-inventory/html/images/%s.png',
    qb    = 'nui://qb-inventory/html/images/%s.png',
    esx   = 'nui://ox_inventory/web/images/%s.png',
}

function Bridge.ImagePath(item)
    return (imagePaths[Bridge.Inventory] or imagePaths.ox):format(item)
end

local core

function Bridge.Core()
    if core then return core end

    if Bridge.Framework == 'qb' then
        core = exports['qb-core']:GetCoreObject()
    elseif Bridge.Framework == 'esx' then
        core = exports.es_extended:getSharedObject()
    elseif Bridge.Framework == 'qbx' and isActive('qb-core') then
        local ok, obj = pcall(function() return exports['qb-core']:GetCoreObject() end)
        core = ok and obj or false
    end

    return core or nil
end

function Bridge.NormalizeJob(job)
    if not job then return nil end

    if Bridge.Framework == 'esx' then
        return {
            name = job.name,
            label = job.label,
            grade = tonumber(job.grade) or 0,
            gradeName = job.grade_name,
            gradeLabel = job.grade_label,
            onDuty = job.onDuty == nil and true or job.onDuty,
            isBoss = job.grade_name == 'boss',
            type = job.type,
        }
    end

    local grade = job.grade or {}

    return {
        name = job.name,
        label = job.label,
        grade = tonumber(grade.level) or 0,
        gradeName = grade.name,
        gradeLabel = grade.name,
        onDuty = job.onduty == true,
        isBoss = job.isboss == true or job.isBoss == true,
        type = job.type,
    }
end

function Bridge.NormalizeGang(gang)
    if not gang or Bridge.Framework == 'esx' then return nil end

    local grade = gang.grade or {}

    return {
        name = gang.name,
        label = gang.label,
        grade = tonumber(grade.level) or 0,
        gradeName = grade.name,
        isBoss = gang.isboss == true or gang.isBoss == true,
    }
end

local ESX_ACCOUNTS = { cash = 'money', dirty = 'black_money' }

function Bridge.Account(account)
    if Bridge.Framework == 'esx' then
        return ESX_ACCOUNTS[account] or account
    end
    return account == 'money' and 'cash' or account
end

function Bridge.Debug(...)
    if GetConvarInt('gtadev:debug', 0) == 1 then
        print(('^3[%s]^7'):format(GetCurrentResourceName()), ...)
    end
end
