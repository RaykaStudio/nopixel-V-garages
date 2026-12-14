local editing = false
local mode = nil
local draft = nil
local focus = nil

function IsGarageEditing()
    return editing
end

local function hints(list)
    if list then exports.ui:displayTextUI(list) else exports.ui:hideTextUI() end
end

local function camDirection()
    local rot = GetGameplayCamRot(2)
    local x, z = math.rad(rot.x), math.rad(rot.z)
    local c = math.abs(math.cos(x))
    return vector3(-math.sin(z) * c, math.cos(z) * c, math.sin(x)), rot.z
end

local probe = nil
local lastHit = nil

local function aimAsync(ignore, distance)
    if probe then
        local status, hit, coords, normal = GetShapeTestResult(probe)
        if status ~= 1 then
            probe = nil
            if status == 2 then lastHit = hit == 1 and { coords = coords, normal = normal } or false end
        end
    end
    if not probe then
        local from = GetGameplayCamCoord()
        local to = from + camDirection() * (distance or 40.0)
        probe = StartShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1 + 16, ignore or PlayerPedId(), 4)
    end
    return lastHit or nil
end

local function aimNow(ignore, distance)
    local from = GetGameplayCamCoord()
    local to = from + camDirection() * (distance or 40.0)
    local handle = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1 + 16, ignore or PlayerPedId(), 4)
    local _, hit, coords, normal = GetShapeTestResult(handle)
    if hit == 1 then return { coords = coords, normal = normal } end
end

local function resetAim()
    probe = nil
    lastHit = nil
end

local groundCache = { x = nil, y = nil, z = nil, result = nil }

local function groundAt(x, y, z)
    local c = groundCache
    if c.x and math.abs(c.x - x) < 0.005 and math.abs(c.y - y) < 0.005 and math.abs(c.z - z) < 0.05 then return c.result end
    local found, gz = GetGroundZFor_3dCoord(x, y, z + 1.0, false)
    c.x, c.y, c.z, c.result = x, y, z, found and gz or z
    return c.result
end

local LOCKED = { 10, 11, 14, 15, 16, 17, 21, 23, 24, 25, 36, 37, 38, 44, 45, 47, 73, 140, 141, 142, 172, 173, 174, 175, 200, 257, 261, 262, 263 }

local function lockControls()
    for _, control in ipairs(LOCKED) do DisableControlAction(0, control, true) end
end

local function pressed(control) return IsDisabledControlJustPressed(0, control) end
local function held(control) return IsDisabledControlPressed(0, control) end

local function scroll()
    if pressed(15) or pressed(261) then return 1 end
    if pressed(14) or pressed(262) then return -1 end
    return 0
end

local function focusEditor(on)
    SetNuiFocus(on, on)
    SetNuiFocusKeepInput(false)
end

local function finish(result)
    mode = nil
    hints(nil)
    resetAim()
    if not editing then return end
    GarageUi('editor:placed', result or { cancel = true })
    focusEditor(true)
end

local function placement(opts)
    local _, camHeading = camDirection()
    local s = {
        x = nil, y = nil, z = nil,
        heading = opts.current and tonumber(opts.current.h) or camHeading,
        locked = false,
        ground = true,
        lift = 0.0,
    }
    if opts.current and tonumber(opts.current.x) then
        s.x, s.y, s.z = opts.current.x, opts.current.y, opts.current.z
        s.locked = true
    end

    local shown
    local function showHints()
        local key = ('%s%s'):format(s.ground, s.locked)
        if key == shown then return end
        shown = key
        local list = {
            { key = 'LMB', text = 'Place' },
            { key = 'SCROLL', text = 'Turn' },
            { key = 'SHIFT', text = 'Fine' },
            { key = 'R', text = 'Square up' },
        }
        if opts.wall then list[#list + 1] = { key = 'X', text = 'Against wall' } end
        for _, extra in ipairs(opts.extra or {}) do list[#list + 1] = extra end
        list[#list + 1] = { key = 'G', text = s.ground and 'Ground snap on' or 'Ground snap off' }
        list[#list + 1] = { key = 'F', text = s.locked and 'Unlock' or 'Lock' }
        list[#list + 1] = { key = 'ARROWS', text = 'Nudge' }
        list[#list + 1] = { key = 'PGUP', text = 'Raise' }
        list[#list + 1] = { key = 'PGDN', text = 'Lower' }
        list[#list + 1] = { key = 'RMB', text = 'Cancel' }
        hints(list)
    end

    while mode == opts.mode do
        lockControls()
        local fine = held(21)
        local dt = GetFrameTime()
        local wheel = scroll()

        if not (opts.onWheel and opts.onWheel(wheel, fine)) then
            s.heading = (s.heading + wheel * (fine and 1.0 or 7.5)) % 360
        end
        if opts.onFrame then opts.onFrame(fine) end

        if pressed(47) then s.ground = not s.ground end
        if pressed(23) then s.locked = not s.locked end
        if pressed(45) then s.heading = (math.floor(s.heading / 90.0 + 0.5) * 90.0) % 360 end

        local hit = not s.locked and aimAsync(opts.ignore and opts.ignore(), opts.distance) or nil

        if opts.wall and pressed(73) then
            local wallHit = aimNow(opts.ignore and opts.ignore(), opts.distance)
            if wallHit and math.abs(wallHit.normal.z) < 0.6 then
                local n = vector3(wallHit.normal.x, wallHit.normal.y, 0.0)
                n = n / #n
                s.heading = (GetHeadingFromVector_2d(n.x, n.y) + 180.0) % 360
                s.x = wallHit.coords.x + n.x * opts.wall
                s.y = wallHit.coords.y + n.y * opts.wall
                s.z = wallHit.coords.z
                s.ground = true
                s.locked = true
            end
        elseif hit then
            s.x, s.y, s.z = hit.coords.x, hit.coords.y, hit.coords.z
        end

        if s.x then
            local nudge = (fine and 0.05 or 0.6) * dt
            local r = math.rad(s.heading)
            local fx, fy = -math.sin(r), math.cos(r)
            local rx, ry = math.cos(r), math.sin(r)
            local moved = false
            if held(172) then s.x, s.y, moved = s.x + fx * nudge, s.y + fy * nudge, true end
            if held(173) then s.x, s.y, moved = s.x - fx * nudge, s.y - fy * nudge, true end
            if held(175) then s.x, s.y, moved = s.x + rx * nudge, s.y + ry * nudge, true end
            if held(174) then s.x, s.y, moved = s.x - rx * nudge, s.y - ry * nudge, true end
            if held(10) then s.lift = s.lift + nudge end
            if held(11) then s.lift = s.lift - nudge end
            if moved then s.locked = true end

            local z = s.ground and groundAt(s.x, s.y, s.z) or s.z
            local final = { x = s.x, y = s.y, z = z + s.lift, h = s.heading }
            opts.draw(final)
            showHints()

            if pressed(24) then return opts.done(final) end
        else
            if opts.hide then opts.hide() end
            showHints()
        end

        if pressed(25) or pressed(200) then break end
        Wait(0)
    end
    return nil
end

local function placeKiosk(data)
    local style = Config.Kiosks[data.style] or Config.Kiosks.parking
    if not IsModelInCdimage(style.model) then return finish({ cancel = true, error = 'The kiosk model is not loaded.' }) end
    lib.requestModel(style.model, 5000)
    local start = GetEntityCoords(PlayerPedId())
    local ghost = CreateObjectNoOffset(style.model, start.x, start.y, start.z - 50.0, false, false, false)
    SetEntityCollision(ghost, false, false)
    SetEntityAlpha(ghost, 200, false)
    FreezeEntityPosition(ghost, true)
    SetEntityVisible(ghost, false, false)
    SetModelAsNoLongerNeeded(style.model)
    local last, visible = nil, false

    local result = placement({
        mode = 'kiosk',
        current = data.current,
        distance = 30.0,
        wall = style.back,
        ignore = function() return ghost end,
        draw = function(p)
            local key = ('%.3f:%.3f:%.3f:%.2f'):format(p.x, p.y, p.z, p.h)
            if key ~= last then
                last = key
                SetEntityCoordsNoOffset(ghost, p.x, p.y, p.z, false, false, false)
                SetEntityRotation(ghost, 0.0, 0.0, p.h, 2, false)
            end
            if not visible then
                visible = true
                SetEntityVisible(ghost, true, false)
            end
        end,
        hide = function()
            if visible then
                visible = false
                SetEntityVisible(ghost, false, false)
            end
        end,
        done = function(p)
            return { target = 'kiosk', data = { x = p.x, y = p.y, z = p.z, h = p.h, style = data.style } }
        end,
    })

    if DoesEntityExist(ghost) then DeleteEntity(ghost) end
    finish(result or { cancel = true })
end

local function placeSpace(data)
    local kind = Config.Kinds[data.kind] or Config.Kinds.car
    local current = data.current
    local size = {
        l = current and tonumber(current.l) or kind.size.l,
        w = current and tonumber(current.w) or kind.size.w,
    }

    local result = placement({
        mode = 'space',
        current = current,
        distance = 40.0,
        extra = {
            { key = 'CTRL', text = 'Scroll for length' },
            { key = 'Q', text = 'Narrower' },
            { key = 'E', text = 'Wider' },
        },
        onWheel = function(wheel, fine)
            if not held(36) then return false end
            size.l = math.max(1.0, math.min(40.0, size.l + wheel * (fine and 0.05 or 0.25)))
            return true
        end,
        onFrame = function(fine)
            if pressed(44) then size.w = math.max(1.0, size.w - (fine and 0.05 or 0.2)) end
            if pressed(38) then size.w = math.min(40.0, size.w + (fine and 0.05 or 0.2)) end
        end,
        draw = function(p)
            DrawSpace({ x = p.x, y = p.y, z = p.z, h = p.h, l = size.l, w = size.w }, 60, 225, 240, 255, data.label)
        end,
        done = function(p)
            return { target = 'space', index = data.index, data = { x = p.x, y = p.y, z = p.z, h = p.h, l = size.l, w = size.w } }
        end,
    })

    finish(result or { cancel = true })
end

local function roam()
    hints({ { key = 'BACKSPACE', text = 'Back to the editor' } })
    while mode == 'roam' do
        DisableControlAction(0, 194, true)
        if IsDisabledControlJustPressed(0, 194) then break end
        Wait(0)
    end
    finish({ cancel = true })
end

local function begin(kind, fn, data)
    if mode then return false end
    mode = kind
    focusEditor(false)
    GarageUi('editor:mode', { placing = true })
    CreateThread(function() fn(data) end)
    return true
end

local function drawDraft()
    if not draft then return end
    local pos = GetEntityCoords(PlayerPedId())
    for i, space in ipairs(draft.spaces or {}) do
        if #(pos - vector3(space.x, space.y, space.z)) < 120.0 then
            if focus == i then
                DrawSpace(space, 255, 214, 64, 255, i)
            else
                DrawSpace(space, 60, 225, 240, 220, i)
            end
        end
    end
    local k = draft.kiosk
    if k and k.x and #(pos - vector3(k.x, k.y, k.z)) < 150.0 then
        DrawMarker(2, k.x, k.y, k.z + 2.3, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.35, 0.35, 0.35, focus == 'kiosk' and 255 or 60, focus == 'kiosk' and 214 or 225, focus == 'kiosk' and 64 or 240, 220, true, true, 2, false, nil, nil, false)
    end
end

local function close()
    if not editing then return end
    editing = false
    mode = nil
    draft = nil
    focus = nil
    hints(nil)
    focusEditor(false)
    GarageUi('editor:close')
end

local function open()
    if editing or IsGarageScreenOpen() then return end
    local result = lib.callback.await('garages:admin:open', false) or {}
    if not result.ok then return Bridge.Notify(result.error or 'You do not have permission to manage garages.', 'error') end
    editing = true
    focusEditor(true)
    local kiosks = {}
    for key, style in pairs(Config.Kiosks) do kiosks[#kiosks + 1] = { id = key, label = style.label } end
    table.sort(kiosks, function(a, b) return a.label < b.label end)
    local kinds = {}
    for key, kind in pairs(Config.Kinds) do kinds[key] = { label = kind.label, size = kind.size } end
    GarageUi('editor:open', { garages = result.garages, jobs = result.jobs, kiosks = kiosks, kinds = kinds, fee = Config.ImpoundFee })
    CreateThread(function()
        while editing do
            if mode ~= 'space' then drawDraft() end
            Wait(0)
        end
    end)
end

exports('OpenEditor', open)
RegisterCommand('garagemanager', function() open() end, false)

RegisterNUICallback('editor:close', function(_, cb)
    close()
    cb(true)
end)

RegisterNUICallback('editor:preview', function(data, cb)
    draft = type(data) == 'table' and data.garage or nil
    focus = type(data) == 'table' and data.focus or nil
    cb(true)
end)

RegisterNUICallback('editor:save', function(data, cb)
    cb(lib.callback.await('garages:admin:save', false, data) or { ok = false })
end)

RegisterNUICallback('editor:delete', function(data, cb)
    cb(lib.callback.await('garages:admin:delete', false, data) or { ok = false })
end)

RegisterNUICallback('editor:teleport', function(data, cb)
    cb(true)
    local x, y, z = tonumber(data and data.x), tonumber(data and data.y), tonumber(data and data.z)
    if not x or not y or not z then return end
    local h = tonumber(data.h) or 0.0
    if data.front then
        local r = math.rad(h)
        x, y = x + math.sin(r) * 1.3, y - math.cos(r) * 1.3
    end
    CreateThread(function()
        local ped = PlayerPedId()
        DoScreenFadeOut(250)
        Wait(260)
        RequestCollisionAtCoord(x, y, z)
        SetEntityCoords(ped, x, y, z + 0.5, false, false, false, false)
        SetEntityHeading(ped, h)
        local timeout = GetGameTimer() + 2000
        while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < timeout do Wait(0) end
        DoScreenFadeIn(250)
    end)
end)

RegisterNUICallback('editor:placeKiosk', function(data, cb)
    cb({ ok = begin('kiosk', placeKiosk, data or {}) })
end)

RegisterNUICallback('editor:placeSpace', function(data, cb)
    cb({ ok = begin('space', placeSpace, data or {}) })
end)

RegisterNUICallback('editor:roam', function(_, cb)
    cb({ ok = begin('roam', roam, {}) })
end)

RegisterNUICallback('editor:spaceFromVehicle', function(data, cb)
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    if vehicle == 0 then return cb({ ok = false, error = 'Sit in a vehicle parked in the space first.' }) end
    local min, max = GetModelDimensions(GetEntityModel(vehicle))
    local pos = GetEntityCoords(vehicle)
    local ground, groundZ = GetGroundZFor_3dCoord(pos.x, pos.y, pos.z + 1.0, false)
    local kind = Config.Kinds[data and data.kind] or Config.Kinds.car
    cb({
        ok = true,
        space = {
            x = pos.x,
            y = pos.y,
            z = ground and groundZ or (pos.z + min.z),
            h = GetEntityHeading(vehicle),
            l = math.max(kind.size.l, (max.y - min.y) + 0.4),
            w = math.max(kind.size.w, (max.x - min.x) + 0.6),
        },
    })
end)

RegisterNUICallback('editor:here', function(_, cb)
    local pos = GetEntityCoords(PlayerPedId())
    cb({ x = pos.x, y = pos.y, z = pos.z })
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and editing then
        hints(nil)
        SetNuiFocus(false, false)
    end
end)
