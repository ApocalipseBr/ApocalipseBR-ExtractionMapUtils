# ApocBR quest packs

Implemented and awaiting dedicated-server validation. The companion mod
`apocbrquests` requires `TheMission42` and `apocbrCarros` on Build 42.22.2
or later. Enable **Load Custom Missions** and install the mods on the server
and clients.

The Workshop (Oficina) quest `apocbrquests_engine_parts` requires at least ten
`Base.EngineParts` in the player's inventory. Claiming grants 75 Mechanics XP
and the player keeps the parts. The quest starts hidden. A server-side
[NPC dialogue action](npc-dialogue-actions.md#repeatable-mission-discovery)
can unlock it using `TM42.API.unlockMission(player, "apocbrquests_engine_parts")`.
That call also discovers Workshop for the player. TheMission shows a
five-second **New quest discovered!** toast with the localized quest name.
Clicking it opens the quest in its category. Discovery notices queue alongside
reward notices and need no configuration. They appear on the first explicit
unlock of each quest. Regular login sync and repeat unlocks refresh the saved
discovery history without replaying the notice.

## Quest discovery from loot

On a multiplayer server, a zombie kill credited to a connected player
has a 1% chance to add one clue to the corpse inventory. Each clue has a
0.5% chance:

- **Workshop Note** (`ApocBRQuests.WorkshopNote`). Take it, then right-click
  it in your inventory and choose **Read quest clue**.
- **Workshop Tag** (`ApocBRQuests.WorkshopTag`). Take it into your inventory
  to discover the quest automatically.

Both clues discover **Meet Carlos** (`apocbrquests_meet_carlos`) for the player
who activates them. The note's item description points to the Scenic Mila car
dealership in Louisville and says the survivors there can help find a car.
Players keep the clues and can pass them to other players.

Accept **Meet Carlos** through TheMission, then start a conversation with
Carlos Oliveira at the dealership. The server confirms arrival and completes
the introduction as soon as his dialogue opens. Carlos's existing dialogue
option remains the way to discover **Spare Engine Parts**. The introduction
gives no item or currency reward and requires no claim.

Edit `apocbrquests/42/media/lua/shared/ApocBRQuestItems.lua` to bind a clue
to a different hidden Discovery quest or change its drop chance. Each rule
contains the full script item type, mission ID, trigger (`read` or
`pickup`), and share of the 10,000-point drop roll. Keep the sum at or below
10,000. A share of zero allows the item to be placed or granted through
other systems without dropping from zombies.

The server derives the quest ID from the clue rule and verifies that a
read request's item ID is in the requesting player's inventory or bags.
Automatic discovery checks the server inventory every 250 ms. This covers
normal loot transfers, ground pickups and bags that already contain a tag.
It also covers items granted directly to the inventory and tags carried at
login. The dedicated-server code calls the existing
`TM42.API.unlockMission`. Use the bundled `themission` mod from this repository
for the default clues. The current quest pack requires TheMission API v8 for
automatic completion of talk quests without rewards. The local Workshop copy
exposes API v3. An unavailable Discovery quest suppresses its clue drop.
Item-triggered discovery requires multiplayer because TheMission's unlock
API requires a server.

The local Build 42 source shows that `IsoZombie.onKilled` fires
`OnZombieDead` after generating the zombie inventory and that `IsoDeadBody`
adopts that inventory. Normal multiplayer pickups and transfers update the
destination inventory in `Transaction.updateItem`. The inventory menu uses
the vanilla `OnFillInventoryObjectContextMenu` hook and
`ISInventoryPane.getActualItems` to handle stacked selections.

The item harness passed with
`npm exec --yes --package=fengari-node-cli -- fengari tests/apocbr-quest-items.lua`
from the repository root. It uses TheMission's server API with
mocked inventory and menu calls to cover both discovery paths, invalid or
stale use requests, player-specific sync, duplicate discovery, drop-roll
boundaries, and automatic completion only after a validated Carlos
conversation. Live loot transfers, the menu and the dealership visit still
need dedicated-server validation.

## Workshop quest follow-up

Once Workshop is discovered, `apocbrquests_return_to_carlos` appears as
`???`. Claiming the Engine Parts reward reveals the follow-up and makes it
available to accept. The follow-up targets Carlos Oliveira (`carlos-oliveira`)
and offers one vehicle spawn key chosen from the Chevalier Dart, Chevalier
Nyala, Chevalier D6, Dash Rancher, and Chevalier Cossette. Accept the follow-up
and use an existing conversation option with Carlos. After the server
confirms arrival, the conversation completes the objective and displays
**Claim quest reward**. That button opens TheMission's vehicle key picker.
Closing the conversation leaves the objective complete and the unclaimed
reward available on the next visit. The NPC interaction requires the patched
dedicated-server dialogue system.

Saved Engine Parts completions already satisfy the follow-up prerequisite.
Older editor overrides pick up the XP reward while retaining their other
fields. A reward delivery already in progress keeps its saved key selection.

`TM42_Server.lua` includes the new quest ID in the unlock's state sync.
`TM42_Logic.lua` applies the catalog and discovery state before showing the
notice. `TM42_UI.lua` uses the existing toast and its English, Brazilian
Portuguese, Spanish, and Korean `IG_UI.json` translations.

Define quests in a companion mod's shared Lua and use
`TM42.API.registerQuestPack(packID, definitions)` from TheMission API version 4.
The registry reloads the Lua definitions in memory and rejects mission IDs
owned by another pack or by TheMission's base catalog. Re-registering the same
pack ID replaces its definitions. The normal world-specific editor overrides
still apply. The quest definitions come from the mod files, and the save holds
player progress and discovery history.

TheMission API version 5 supports `chooseItemReward = true` for personal
quests. Each fixed item reward is one choice. Claims validate the selected
item against the current quest and retain the choice if delivery must be
retried. Editor saves made before a quest gained item choices retain their
other fields and use the new authored reward list. A delivery already
recorded before the update resumes with its saved reward.

The authoring helpers accept a `category` string as the trail ID and display
name or translation key, and accept `hidden = true` to make the quest require
discovery. The first quest unlocked in that category reveals its trail.
Other hidden quests in that trail show as `???`. A quest authored with
`hidden = false` becomes visible as soon as the same trail is discovered.
Existing definitions using `sequenceID` and `trailKind = "discovery"`
continue to work.

TheMission API version 6 adds the **Talk to an NPC** mission type in the
editor and in Lua. Set `npcID` to the NPC's stable ID. Set `npcName` to a
display name or translation key, or omit it to display the ID. In a Lua
Discovery quest, `hidden = true` and `discoverOnPrerequisite = true` reveal
the quest once its `after` mission is marked complete.

API version 7 connects those objectives to NPC dialogue. The server adapter
calls `npcQuestRewards` with the authenticated player and NPC key after
validated arrival. TheMission saves the conversation in the active mission
snapshot, and trusts that saved event when handling client progress updates.
The dialogue panel receives claim choices scoped to its current session.
These choices are Lua actions independent of the database dialogue graph.

The adapter checks the same NPC, session token and native interaction range
before calling `claimNpcQuestReward`. TheMission owns selection validation,
delivery and retries. A reward pending delivery keeps the player's original
selection. The quest log displays progress and directs players to the NPC to
claim. Both SQL-backed and Lua-authored dialogue use the same quest integration.

API version 8 completes an accepted **Talk to an NPC** quest with no rewards
when the validated conversation first opens. Talk quests with rewards use
the existing claim flow.

```lua
A.talk({
    id = "apocbrquests_return_to_carlos",
    category = "IGUI_ApocBRQuests_Category_Workshop",
    title = "IGUI_ApocBRQuests_ReturnToCarlos_Title",
    description = "IGUI_ApocBRQuests_ReturnToCarlos_Description",
    hidden = true,
    after = "apocbrquests_engine_parts",
    discoverOnPrerequisite = true,
    npcID = "carlos-oliveira",
    npcName = "Carlos Oliveira",
    rewards = { A.rewardItem("ApocBRCarKeys.SpawnKey_SmallCar", 1) }
})
```

The quest and its translations are in `apocbrquests/42/media/lua/shared/`.
The registration API and registry live in `themission/42/media/lua/shared/`.

Verification used
`npm exec --yes --package=fengari-node-cli -- fengari tests/apocbr-quests.lua`.
The Lua harness covers registration, the ten-item threshold, XP and parts
retention, reveal on claim, NPC target validation, conversation progress
sync, stale saves, and the five key choices. It uses the SQL-backed dialogue
adapter with a mocked native API to check wrong NPCs, closed sessions, range,
delivery retries, and duplicate claims. It also verifies that a single Carlos
conversation can finish the introduction while preserving the progress and
claim option of an already-active return quest.

The NPC dialogue and panel harnesses exercise the runtime button, picker
submission, dismissal, and normal graph navigation. Run
`npm exec --yes --package=fengari-node-cli -- fengari tests/human-dialogue.lua`,
`tests/human-dialogue-panel.lua` and `tests/human-dialogue-graphs.lua` with the
same runner. In-game multiplayer validation remains pending.

The discovery toast harness passed with
`npm exec --yes --package=fengari-node-cli -- fengari tests/themission-discovery-toast.lua`.
It exercises the server unlock, client sync and catalog timing, notice text,
queue and expiry, click destination, and silent reconnects. The engine's
player-targeted `sendServerCommand` and `OnServerCommand` dispatch were checked
in the local Build 42 decompiled sources. On-screen rendering still needs
in-game validation.
