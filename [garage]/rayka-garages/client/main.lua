GarageList = {}
local blips = {}

function GarageUi(kind, payload)
    SendNUIMessage({ type = kind, _argsJson = json.encode({ payload == nil and false or payload }) })
end

function GarageById(id)
    id = tonumber(id)
    for _, garage in ipairs(GarageList) do
        if garage.id == id then return garage end
    end
end

function CanUseGarage(garage)
    if garage.access ~= 'job' then return true end
    local job = Bridge.GetJob()
    if not job then return false end
    for _, entry in ipairs(garage.jobs or {}) do
        if entry.name == job.name and (job.grade or 0) >= (tonumber(entry.grade) or 0) then
            return job.onDuty ~= false
        end
    end
    return false
end

function VehicleKind(vehicle)
    local class = GetVehicleClass(vehicle)
    if class == 14 then return 'boat' end
    if class == 15 or class == 16 then return 'air' end
    return 'car'
end

function InSpace(space, pos, margin)
    local dx, dy = pos.x - space.x, pos.y - space.y
    local r = math.rad(space.h or 0.0)
    local forward = -dx * math.sin(r) + dy * math.cos(r)
    local side = dx * math.cos(r) + dy * math.sin(r)
    return math.abs(forward) <= (space.l or 5.6) / 2 + margin
        and math.abs(side) <= (space.w or 2.9) / 2 + margin
        and math.abs(pos.z - (space.z or pos.z)) < 4.0
end

function SpaceCorners(space)
    local r = math.rad(space.h or 0.0)
    local fx, fy = -math.sin(r), math.cos(r)
    local rx, ry = math.cos(r), math.sin(r)
    local hl, hw = (space.l or 5.6) / 2, (space.w or 2.9) / 2
    local z = (space.z or 0.0) + 0.03
    local function at(f, s) return vector3(space.x + fx * f + rx * s, space.y + fy * f + ry * s, z) end
    return at(hl, -hw), at(hl, hw), at(-hl, hw), at(-hl, -hw)
end

function DrawSpace(space, r, g, b, a, label)
    local c1, c2, c3, c4 = SpaceCorners(space)
    DrawLine(c1.x, c1.y, c1.z, c2.x, c2.y, c2.z, r, g, b, a)
    DrawLine(c2.x, c2.y, c2.z, c3.x, c3.y, c3.z, r, g, b, a)
    DrawLine(c3.x, c3.y, c3.z, c4.x, c4.y, c4.z, r, g, b, a)
    DrawLine(c4.x, c4.y, c4.z, c1.x, c1.y, c1.z, r, g, b, a)
    local mid = (c1 + c2) / 2
    local centre = vector3(space.x, space.y, (space.z or 0.0) + 0.03)
    local tip = centre + (mid - centre) * 0.55
    local back = centre + (mid - centre) * 0.15
    local side = (c2 - c1) / #(c2 - c1) * 0.45
    DrawLine(back.x - side.x, back.y - side.y, back.z, tip.x, tip.y, tip.z, r, g, b, a)
    DrawLine(back.x + side.x, back.y + side.y, back.z, tip.x, tip.y, tip.z, r, g, b, a)
    if label then
        local onScreen, sx, sy = GetScreenCoordFromWorldCoord(centre.x, centre.y, centre.z + 0.2)
        if onScreen then
            SetTextFont(4)
            SetTextScale(0.0, 0.42)
            SetTextColour(r, g, b, a)
            SetTextCentre(true)
            SetTextOutline()
            BeginTextCommandDisplayText('STRING')
            AddTextComponentSubstringPlayerName(tostring(label))
            EndTextCommandDisplayText(sx, sy)
        end
    end
end

function FreeSpace(garage)
    for i, space in ipairs(garage.spaces or {}) do
        local radius = math.max(1.4, math.min(space.w or 2.9, space.l or 5.6) * 0.45)
        if not IsAnyVehicleNearPoint(space.x, space.y, space.z + 0.5, radius) then return i end
    end
end

local function clearBlips()
    for _, blip in pairs(blips) do
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end
    blips = {}
end

local function refreshBlips()
    clearBlips()
    for _, garage in ipairs(GarageList) do
        local where = garage.kiosk or garage.spaces[1]
        if garage.blip and where and CanUseGarage(garage) then
            local blip = AddBlipForCoord(where.x, where.y, where.z)
            local sprite = garage.access == 'impound' and Config.ImpoundBlip or (Config.Kinds[garage.kind] or Config.Kinds.car).blip
            SetBlipSprite(blip, sprite)
            SetBlipScale(blip, 0.7)
            SetBlipColour(blip, Config.BlipColour)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(garage.name)
            EndTextCommandSetBlipName(blip)
            blips[garage.id] = blip
        end
    end
end

local function apply(list)
    GarageList = type(list) == 'table' and list or {}
    refreshBlips()
    TriggerEvent('garages:client:changed')
end

RegisterNetEvent('garages:client:sync', apply)

CreateThread(function()
    while not Bridge.IsLoggedIn() do Wait(500) end
    apply(lib.callback.await('garages:snapshot', false))
end)

Bridge.On('loaded', function() apply(lib.callback.await('garages:snapshot', false)) end)
Bridge.On('job', refreshBlips)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then clearBlips() end
end)
