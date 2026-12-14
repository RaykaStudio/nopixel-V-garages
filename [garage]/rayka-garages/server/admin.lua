local ACCESS = { public = true, job = true, impound = true }

local function isAdmin(src)
    return Bridge.HasPermission(src, Config.AdminLevel)
end

local function num(value, min, max, fallback)
    value = tonumber(value)
    if not value or value ~= value then return fallback end
    if min and value < min then value = min end
    if max and value > max then value = max end
    return value
end

local function text(value, max)
    value = tostring(value or ''):gsub('[%c<>]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    if value == '' then return nil end
    return value:sub(1, max)
end

local function jobsList()
    local out = {}
    for name, job in pairs(Bridge.GetJobs() or {}) do
        local grades = {}
        for key, grade in pairs(job.grades or {}) do
            local level = tonumber(grade.grade) or tonumber(key)
            if level then grades[#grades + 1] = { grade = level, label = grade.label or grade.name or ('Grade ' .. level) } end
        end
        table.sort(grades, function(a, b) return a.grade < b.grade end)
        out[#out + 1] = { name = job.name or name, label = job.label or name, grades = grades }
    end
    table.sort(out, function(a, b) return a.label:lower() < b.label:lower() end)
    return out
end

local function clean(input)
    if type(input) ~= 'table' then return nil, 'Nothing to save.' end
    local name = text(input.name, 48)
    if not name then return nil, 'Give the garage a name.' end
    local kind = Config.Kinds[input.kind] and input.kind or 'car'
    local access = ACCESS[input.access] and input.access or 'public'

    local jobs = {}
    if access == 'job' then
        for _, entry in ipairs(type(input.jobs) == 'table' and input.jobs or {}) do
            local jobName = text(entry.name, 64)
            if jobName and #jobs < 16 then jobs[#jobs + 1] = { name = jobName, grade = math.floor(num(entry.grade, 0, 50, 0)) } end
        end
        if #jobs == 0 then return nil, 'Pick at least one job that may use this garage.' end
    end

    local kiosk
    if type(input.kiosk) == 'table' and tonumber(input.kiosk.x) then
        local k = input.kiosk
        kiosk = {
            x = num(k.x, -10000, 10000, 0.0), y = num(k.y, -10000, 10000, 0.0), z = num(k.z, -500, 3000, 0.0),
            h = num(k.h, -360, 720, 0.0) % 360,
            style = Config.Kiosks[k.style] and k.style or 'parking',
        }
    end

    local spaces = {}
    for _, s in ipairs(type(input.spaces) == 'table' and input.spaces or {}) do
        if #spaces < 60 and tonumber(s.x) then
            spaces[#spaces + 1] = {
                x = num(s.x, -10000, 10000, 0.0), y = num(s.y, -10000, 10000, 0.0), z = num(s.z, -500, 3000, 0.0),
                h = num(s.h, -360, 720, 0.0) % 360,
                l = num(s.l, 1.0, 40.0, Config.Kinds[kind].size.l),
                w = num(s.w, 1.0, 40.0, Config.Kinds[kind].size.w),
            }
        end
    end

    local fleet = {}
    if access == 'job' then
        for _, f in ipairs(type(input.fleet) == 'table' and input.fleet or {}) do
            local model = text(f.model, 32)
            if model and model:match('^[%w_]+$') and #fleet < 60 then
                fleet[#fleet + 1] = {
                    model = model:lower(),
                    label = text(f.label, 40) or model,
                    grade = math.floor(num(f.grade, 0, 50, 0)),
                    livery = math.floor(num(f.livery, 0, 50, 0)),
                }
            end
        end
    end

    return {
        name = name,
        kind = kind,
        access = access,
        jobs = jobs,
        blip = input.blip == true,
        kiosk = kiosk,
        spaces = spaces,
        fleet = fleet,
        fee = math.floor(num(input.fee, 0, 1000000, Config.ImpoundFee)),
    }
end

local function full()
    local out = {}
    for _, garage in pairs(Garages.list) do out[#out + 1] = garage end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

lib.callback.register('garages:admin:open', function(src)
    if not isAdmin(src) then return { ok = false, error = 'You do not have permission to manage garages.' } end
    return { ok = true, garages = full(), jobs = jobsList() }
end)

lib.callback.register('garages:admin:save', function(src, input)
    if not isAdmin(src) then return { ok = false, error = 'You do not have permission to manage garages.' } end
    local garage, err = clean(input)
    if not garage then return { ok = false, error = err } end
    local id = tonumber(input.id)
    if id and Garages.list[id] then
        Garages.Update(id, garage)
    else
        id = Garages.Insert(garage)
    end
    Garages.Load()
    Garages.Sync()
    return { ok = true, id = id, garages = full() }
end)

lib.callback.register('garages:admin:delete', function(src, data)
    if not isAdmin(src) then return { ok = false, error = 'You do not have permission to manage garages.' } end
    local id = tonumber(data and data.id)
    if not id or not Garages.list[id] then return { ok = false, error = 'That garage no longer exists.' } end
    Vehicles.ReleaseGarage(id)
    MySQL.update.await('DELETE FROM gtadev_garages WHERE id = ?', { id })
    Garages.Load()
    Garages.Sync()
    return { ok = true, garages = full() }
end)

lib.callback.register('garages:admin:allowed', function(src)
    return isAdmin(src)
end)
