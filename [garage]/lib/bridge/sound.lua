function Bridge.PlaySound(name)
    if name and GetResourceState('lib') == 'started' then exports.lib:PlaySound(name) end
end

RegisterNUICallback('gtadev:ui:sound', function(data, cb)
    cb({})
    Bridge.PlaySound(type(data) == 'table' and data.name or nil)
end)
