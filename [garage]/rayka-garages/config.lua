Config = {}

Config.AdminLevel = 'admin'
Config.ImpoundFee = 500
Config.KioskRange = 6.0
Config.SpaceRange = 45.0
Config.KioskStream = 90.0

Config.Kinds = {
    car = { label = 'Cars', blip = 357, size = { l = 5.6, w = 2.9 } },
    boat = { label = 'Boats', blip = 356, size = { l = 10.0, w = 4.5 } },
    air = { label = 'Aircraft', blip = 360, size = { l = 13.0, w = 13.0 } },
}

Config.ImpoundBlip = 68
Config.BlipColour = 3

Config.Kiosks = {
    np = {
        label = 'Garage Manager',
        title = 'Garage Manager',
        model = `pd_garage_kiosk`,
        off = `pd_garage_kiosk_off`,
        screen = {
            tl = vector3(-0.3250, -0.0655, 1.5515),
            tr = vector3(0.3250, -0.0655, 1.5515),
            bl = vector3(-0.3250, -0.0655, 0.7685),
            br = vector3(0.3250, -0.0655, 0.7685),
        },
        prompt = vector3(0.0, -0.12, 0.95),
        back = 0.17,
    },
    parking = {
        label = 'Parking',
        title = 'Parking',
        model = `parking_kiosk`,
        off = `parking_kiosk_off`,
        screen = {
            tl = vector3(-0.2100, -0.0560, 1.6450),
            tr = vector3(0.2100, -0.0560, 1.6450),
            bl = vector3(-0.2100, -0.0560, 1.1390),
            br = vector3(0.2100, -0.0560, 1.1390),
        },
        prompt = vector3(0.0, -0.12, 1.25),
        back = 0.15,
    },
}

Config.Camera = { fov = 40.0, fill = 0.8, easeIn = 650, easeOut = 450, overscan = 0.003 }

Config.Seed = {
    {
        name = 'MRPD Garage',
        kind = 'car',
        access = 'job',
        jobs = {
            { name = 'police', grade = 0 },
            { name = 'sheriff', grade = 0 },
            { name = 'statepolice', grade = 0 },
            { name = 'ranger', grade = 0 },
            { name = 'corrections', grade = 0 },
        },
        blip = false,
        kiosk = { x = 487.7110, y = -1057.9252, z = 19.4211, h = 87.13, style = 'np' },
        spaces = {
            { x = 485.490, y = -1055.190, z = 19.42, h = 0.0, l = 5.8, w = 2.9 },
            { x = 482.298, y = -1055.190, z = 19.42, h = 0.0, l = 5.8, w = 2.9 },
            { x = 479.035, y = -1055.190, z = 19.42, h = 0.0, l = 5.8, w = 2.9 },
            { x = 475.835, y = -1055.190, z = 19.42, h = 0.0, l = 5.8, w = 2.9 },
            { x = 472.623, y = -1055.190, z = 19.42, h = 0.0, l = 5.8, w = 2.9 },
            { x = 469.363, y = -1055.190, z = 19.42, h = 0.0, l = 5.8, w = 2.9 },
            { x = 466.095, y = -1055.190, z = 19.42, h = 0.0, l = 5.8, w = 2.9 },
        },
        fleet = {
            { model = 'police', label = 'Stanier', grade = 0, livery = 0 },
            { model = 'police2', label = 'Buffalo', grade = 0, livery = 0 },
            { model = 'police3', label = 'Interceptor', grade = 1, livery = 0 },
            { model = 'police4', label = 'Unmarked Cruiser', grade = 2, livery = 0 },
            { model = 'policet', label = 'Transport Van', grade = 1, livery = 0 },
            { model = 'policeb', label = 'Police Bike', grade = 1, livery = 0 },
            { model = 'fbi', label = 'Unmarked Buffalo', grade = 3, livery = 0 },
            { model = 'fbi2', label = 'Unmarked Granger', grade = 3, livery = 0 },
            { model = 'sheriff', label = 'Sheriff Cruiser', grade = 0, livery = 0 },
            { model = 'sheriff2', label = 'Sheriff SUV', grade = 0, livery = 0 },
            { model = 'riot', label = 'Riot Van', grade = 3, livery = 0 },
        },
    },
    {
    name = 'MRPD Outdoor Garage',
    kind = 'car',
    access = 'job',
    jobs = {
        { name = 'police', grade = 0 },
    },
    blip = false,
    kiosk = { x = 491.9782, y = -1057.3707, z = 28.5709, h = 317.1283, style = 'np' },
    spaces = {
        { x = 0.0, y = 0.0, z = 28.57, h = 0.0, l = 5.8, w = 2.9 },
    },
    fleet = {
        { model = 'police', label = 'Stanier', grade = 0, livery = 0 },
    },
},
}
