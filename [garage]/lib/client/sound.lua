local FRONTEND = 'HUD_FRONTEND_MP_SOUNDSET'

local SOUNDS = {
    nav       = { 'NAV_UP_DOWN', FRONTEND },
    sweep     = { 'NAV_LEFT_RIGHT', FRONTEND },
    tab       = { 'NAV_LEFT_RIGHT', FRONTEND },
    select    = { 'SELECT', FRONTEND },
    back      = { 'CANCEL', FRONTEND },
    cancel    = { 'CANCEL', FRONTEND },
    toggleOn  = { 'SELECT', FRONTEND },
    toggleOff = { 'CANCEL', FRONTEND },
    error     = { 'ERROR', FRONTEND },
    yes       = { 'SELECT', FRONTEND },
    no        = { 'CANCEL', FRONTEND },
    purchase  = { 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET' },
    save      = { 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET' },
}

local function play(name)
    local entry = SOUNDS[name]
    if entry then PlaySoundFrontend(-1, entry[1], entry[2], true) end
end

RegisterNUICallback('gtadev:ui:sound', function(data, cb)
    cb({})
    play(type(data) == 'table' and data.name or nil)
end)

exports('PlaySound', play)
