local shared = "themission/42/media/lua/shared/"
local companion = "apocbrquests/42/media/lua/shared/"
package.path = shared .. "?.lua;" .. companion .. "?.lua;" .. package.path

local checks = 0
local function check(value, message)
    checks = checks + 1
    assert(value, message)
end

require "TM42_API"
require "ApocBRQuests"

local questID = "apocbrquests_engine_parts"
local category = "IGUI_ApocBRQuests_Category_Workshop"
local quest = assert(TM42.getMissionById(questID))
check(ModData == nil, "Lua quests register without world storage")
check(TM42.API.isCompatible(4), "registration is covered by the public API version")
check(quest.type == "gather" and quest.requiredItem == "Base.EngineParts" and quest.targetCount == 10,
    "the workshop quest requires ten spare engine parts")
check(quest.exactItem and not quest.consumeRequiredItems and quest.rewards[1].type == "Base.Wrench",
    "only exact engine parts count, players keep the parts, and the quest has a claim reward")

function getTextOrNull(key)
    if key == category then return "Workshop" end
end
check(quest.sequenceID == category and TM42.getSequenceDisplayName(category) == "Workshop",
    "the authoring category is a localized trail ID")
check(quest.hidden and TM42.isDiscoverySequence(category), "hidden opts the category into discovery")
check(TM42.getMissionDiscoveryState({}, quest) == "hidden", "the category is initially absent")
local modData = { [TM42.Keys.discoveries] = { missions = {}, sequences = { [category] = true } } }
check(TM42.getMissionDiscoveryState(modData, quest) == "unknown", "a discovered category shows the hidden quest as ???")
check(not TM42.isMissionUnlocked(modData, quest), "category discovery alone does not enable acceptance")
modData[TM42.Keys.discoveries].missions[questID] = true
check(TM42.getMissionDiscoveryState(modData, quest) == "open" and TM42.isMissionUnlocked(modData, quest),
    "quest discovery reveals the quest and allows normal acceptance")

require "TM42_MissionItems"
local owned = 9
local player = {}
TM42.countInventoryItemsByType = function(owner, item, variants)
    check(owner == player and item == "Base.EngineParts" and variants == false, "gather checks the exact type")
    return owned
end
check(not TM42.isMissionReady(player, quest, modData), "nine parts are below the objective")
owned = 10
check(TM42.isMissionReady(player, quest, modData), "ten parts satisfy the objective")

local A = TM42.MissionAuthoring
local visible = A.gather({
    id = "fixture_workshop_visible", category = category, hidden = false, item = "Base.EngineParts",
    count = 1, rewards = { A.rewardItem("Base.Wrench", 1) }
})
check(TM42.API.registerQuestPack("fixture", { visible }), "an additional pack can register separately")
local sibling = assert(TM42.getMissionById(visible.id))
check(TM42.getMissionDiscoveryState({}, sibling) == "hidden"
    and TM42.getMissionDiscoveryState(modData, sibling) == "open",
    "an explicitly public sibling is visible once its category is discovered")
visible.count = 100
check(TM42.rebuildMissionRegistry(true) and TM42.getMissionById(visible.id).targetCount == 1,
    "the registry owns its own snapshot and pack definitions survive a rebuild")
local ok, reason = TM42.API.registerQuestPack("collision", { quest })
check(not ok and reason == "duplicate_mission_id", "another pack cannot claim the same quest ID")
ok, reason = TM42.API.registerQuestPack("fixture", { { id = "invalid" } })
check(not ok and reason == "invalid_mission" and TM42.getMissionById(sibling.id), "a rejected update preserves the previous pack")

require "TM42_MissionCatalog"
TM42.isValidItemType = function(itemType)
    return itemType == "Base.EngineParts" or itemType == "Base.Wrench"
end
local catalog = TM42.MissionCatalog
local edited = catalog.getEditableDefinition(quest)
edited.title = "Edited"
edited.hidden = nil -- The current editor does not submit the Lua-only setting.
local override = assert(catalog.sanitizeMission(edited, quest, questID))
check(TM42.applyRuntimeMissionCatalog({ missions = { override } }, true)
    and TM42.getMissionById(questID).title == "Edited" and TM42.getMissionById(questID).hidden,
    "saved overrides still apply over file quests and preserve their discovery settings")
print("Passed " .. checks .. " ApocBR quest pack checks.")
