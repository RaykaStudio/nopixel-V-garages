if Bridge then return end

local LIB = 'lib'

if GetResourceState(LIB) == 'missing' then
    error(('^1%s requires lib to be installed^0'):format(GetCurrentResourceName()), 0)
end

local function include(path)
    local chunk = LoadResourceFile(LIB, path)
    if not chunk then
        error(('^1unable to load %s/%s^0'):format(LIB, path), 0)
    end

    local fn, err = load(chunk, ('@@%s/%s'):format(LIB, path))
    if not fn then error(err, 0) end

    return fn()
end

include('bridge/shared.lua')

if IsDuplicityVersion() then
    include('bridge/server.lua')
else
    include('bridge/client.lua')
    include('bridge/target.lua')
    include('bridge/sound.lua')
end
