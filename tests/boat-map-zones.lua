local mod = "AquasarYatchClub/"
local server = "/media/lua/server/"
local originalPath = package.path

-- Model the installed Tsar module, which no longer exports loadTsarZone.
package.loaded["metazones/TSARZones.lua"] = true

for _, version in ipairs({ "common", "42.17" }) do
    local directory = mod .. version .. server
    package.path = directory .. "?.lua;" .. mod .. "common" .. server .. "?.lua;" .. originalPath

    local callbacks = {}
    Events = { OnLoadMapZones = { Add = function(callback)
        callbacks[#callbacks + 1] = callback
    end } }

    local registrations = {}
    local checked = false
    local world = {}
    function world:registerVehiclesZone(...)
        assert(not checked, "Vehicle zones must be registered before the check")
        registrations[#registrations + 1] = { ... }
    end
    function world:checkVehiclesZones()
        assert(not checked, "Expected one check per map load")
        checked = true
    end
    function getWorld()
        return world
    end

    dofile(directory .. "metazones/aquaZones.lua")
    assert(#callbacks == 1, "Expected one map-zone callback in " .. version)
    assert(#registrations == 0 and not checked, "Expected registration only during map loading")
    callbacks[1]()

    local zones = require "metazones/AquaParkingStalls"
    assert(#zones == 110, "Expected all existing boat stalls")
    assert(#registrations == #zones and checked, "Expected all stalls to be registered and checked")
    for index, zone in ipairs(zones) do
        local args = registrations[index]
        assert(args[1] == zone.name and args[2] == "ParkingStall")
        assert(args[3] == zone.x and args[4] == zone.y and args[5] == zone.z)
        assert(args[6] == zone.width and args[7] == zone.height and args[8] == zone.properties)
    end
    assert(registrations[1][8].Direction == "W" and registrations[6][8] == nil)
end

print("Boat map zones passed for common and 42.17")
