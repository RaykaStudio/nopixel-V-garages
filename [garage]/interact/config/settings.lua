local MID_ENGINE_VEHICLES = {
  [`ninef`] = true,
  [`adder`] = true,
  [`vagner`] = true,
  [`t20`] = true,
  [`infernus`] = true,
  [`zentorno`] = true,
  [`reaper`] = true,
  [`comet2`] = true,
  [`comet3`] = true,
  [`jester`] = true,
  [`jester2`] = true,
  [`cheetah`] = true,
  [`cheetah2`] = true,
  [`prototipo`] = true,
  [`turismor`] = true,
  [`pfister811`] = true,
  [`ardent`] = true,
  [`nero`] = true,
  [`nero2`] = true,
  [`tempesta`] = true,
  [`vacca`] = true,
  [`bullet`] = true,
  [`osiris`] = true,
  [`entityxf`] = true,
  [`turismo2`] = true,
  [`fmj`] = true,
  [`re7b`] = true,
  [`tyrus`] = true,
  [`italigtb`] = true,
  [`penetrator`] = true,
  [`monroe`] = true,
  [`ninef2`] = true,
  [`stingergt`] = true,
  [`surfer`] = true,
  [`surfer2`] = true,
  [`gp1`] = true,
  [`autarch`] = true,
  [`tyrant`] = true,
}

local function toggleVehicleDoor(vehicle, door)
  if GetVehicleDoorLockStatus(vehicle) < 2 then
    if GetVehicleDoorAngleRatio(vehicle, door) > 0.0 then
      SetVehicleDoorShut(vehicle, door, false)
    else
      SetVehicleDoorOpen(vehicle, door, false)
    end
  end
end

local Settings = {
  Debug = GetConvarInt('gtadev:debug', 0) == 1,

  Textures = {
    key = 'key',
    dot = 'dot',
    crosshair = 'crosshair',
    font = 'font',
  },

  Prompt = {
    key = 'E',
    uppercase = true,
    textHeight = 0.0125,
    keySize = 0.0167,
    keyTextHeight = 0.0095,
    keyGap = 0.0075,
    dotSize = 0.0155,
    crosshairSize = 0.0055,
    crosshair = true,
    hoverRadius = 0.06,
    rowSpacing = 0.024,
    textColor = { 255, 255, 255, 255 },
    keyColor = { 255, 255, 255, 255 },
    keyTextColor = { 20, 20, 20, 255 },
    dimmedAlpha = 140,
    shadowAlpha = 110,
    cycleStyle = true,
    cycleLegend = true,
    cycleTextHeight = 0.0135,
    ringSize = 0.022,
    barColor = { 53, 214, 230, 255 },
    barWidth = 0.0016,
    barHeight = 0.028,
    barGap = 0.012,
    legendCycleKey = 'SCROLL',
    legendCycleText = 'CYCLE OPTION',
  },

  Disable = {
    onDeath = true,
    onNuiFocus = true,
    onVehicle = true,
    onHandCuff = true,
  },

  nearbyObjectDistance = 20.0,
  nearbyVehicleDistance = 4.0,
  nearbyPlayerDistance = 6.0,

  vehicleBoneDefaults = {
    enabled = true,
    bones = {
      ['boot'] = {
        distance = 3.0,
        interactDst = 1.5,
        offset = vec3(0.0, 1.0, 0.0),
        options = {
          {
            name = 'interact:trunk',
            label = 'Trunk',
            action = function(entity)
              toggleVehicleDoor(entity, MID_ENGINE_VEHICLES[GetEntityModel(entity)] and 4 or 5)
            end,
          },
        },
      },
    },
  },
}

return Settings
