# ApocBR quest packs

Implemented and awaiting dedicated-server validation. The companion mod
`apocbrquests` requires `TheMission42` on Build 42.22.2 or later. Enable
**Load Custom Missions** and install both mods on the server and clients.

The Workshop quest `apocbrquests_engine_parts` requires at least ten
`Base.EngineParts` in the player's inventory. The player keeps the parts and
receives a wrench on claim. The quest starts hidden. A future discovery trigger
can call `TM42.API.unlockMission(player, "apocbrquests_engine_parts")` on the
server. That call also discovers Workshop for the player.

Define quests in a companion mod's shared Lua and use
`TM42.API.registerQuestPack(packID, definitions)` from TheMission API version 4.
The registry reloads the Lua definitions in memory and rejects mission IDs
owned by another pack or by TheMission's base catalog. Re-registering the same
pack ID replaces its definitions. The normal world-specific editor overrides
still apply. The quest definitions come from the mod files, and the save holds
player progress and discovery history.

The authoring helpers accept a `category` string as the trail ID and display
name or translation key, and accept `hidden = true` to make the quest require
discovery. The first quest unlocked in that category reveals its trail.
Other hidden quests in that trail show as `???`. A quest authored with
`hidden = false` becomes visible as soon as the same trail is discovered.
Existing definitions using `sequenceID` and `trailKind = "discovery"`
continue to work.

The quest and its translations are in `apocbrquests/42/media/lua/shared/`.
The registration API and registry live in `themission/42/media/lua/shared/`.

Verification used
`npm exec --yes --package=fengari-node-cli -- fengari tests/apocbr-quests.lua`.
The Lua harness checks storage-free registration, the ten-item threshold,
visibility, collision handling, rebuilds, and editor overrides. Multiplayer
pack loading and reward claim still need an in-game check.
