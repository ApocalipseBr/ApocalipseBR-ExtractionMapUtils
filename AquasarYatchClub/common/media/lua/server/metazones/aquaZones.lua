local parkingStalls = require "metazones/AquaParkingStalls"

Events.OnLoadMapZones.Add(function()
    local world = getWorld()
    for _, zone in ipairs(parkingStalls) do
        world:registerVehiclesZone(
            zone.name, zone.type, zone.x, zone.y, zone.z, zone.width, zone.height, zone.properties
        )
    end
    world:checkVehiclesZones()
end)
