# Boat parking stall registration

On Build 42.23.0-RC3, Aquatsar Yacht Club raised a Lua error from
`aquaZones.lua:4` during `OnLoadMapZones`. The installed `TSAR_APOC`
dependency registers its own trailer zones directly and no longer defines the
global `loadTsarZone` that the boat mod called.

Both the `common` and `42.17` copies of `aquaZones.lua` now register the
existing parking stalls from the common `metazones/AquaParkingStalls.lua`
module. The callback passes each stall's geometry and optional direction to
`IsoWorld.registerVehiclesZone`, then calls `checkVehiclesZones`. The
installed vanilla `metazoneHandler.lua` uses the same registration and check
methods. Decompiled `IsoMetaGrid.registerVehiclesZone` accepts the
`ParkingStall` type, which all 110 entries use.

## Verification

Run `npm.cmd exec --yes --package=fengari-node-cli -- fengari tests/boat-map-zones.lua`
from the repository root. The harness reproduced the nil call with the old
loader and passed for both patched loaders. It verifies that all 110 stalls
register during map loading, with their geometry and optional properties, and
that the zone check runs after registration. Map loading and boat spawning still
need in-game validation.
