CreateThread(function()
    while true do
        if IsNuiFocused() then
            InvalidateIdleCam()
            InvalidateVehicleIdleCam()
            Wait(1000)
        else
            Wait(500)
        end
    end
end)
