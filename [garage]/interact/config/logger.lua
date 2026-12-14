local settings = require 'config.settings'

return {
    debug = function(_, message, ...)
        if not settings.Debug then return end
        print(('[DEBUG] %s'):format(message:format(...)))
    end,
    error = function(_, message, ...)
        print(('^1[ERROR] %s^0'):format(message:format(...)))
    end
}
