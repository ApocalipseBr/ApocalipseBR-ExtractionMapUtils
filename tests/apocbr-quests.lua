local shared = "themission/42/media/lua/shared/"
local companion = "apocbrquests/42/media/lua/shared/"
local lua = "themission/42/media/lua/"
package.path = shared .. "?.lua;" .. companion .. "?.lua;" .. lua .. "server/?.lua;" .. lua .. "client/?.lua;" .. package.path

function getRealTimestamp() return 100 end

local checks = 0
local function check(value, message)
    checks = checks + 1
    assert(value, message)
end

require "TM42_API"
require "ApocBRQuests"

local questID = "apocbrquests_engine_parts"
local meetID = "apocbrquests_meet_carlos"
local returnID = "apocbrquests_return_to_carlos"
local category = "IGUI_ApocBRQuests_Category_Workshop"
local quest = assert(TM42.getMissionById(questID))
local returnQuest = assert(TM42.getMissionById(returnID))
check(ModData == nil, "Lua quests register without world storage")
check(TM42.API.isCompatible(6), "the public API supports conversation objectives")
check(quest.type == "gather" and quest.requiredItem == "Base.EngineParts" and quest.targetCount == 10,
    "the workshop quest requires ten spare engine parts")
check(quest.exactItem and not quest.consumeRequiredItems, "only exact engine parts count and players keep the parts")
check(quest.xpPerk == "Mechanics" and quest.xpAmount == 75 and #quest.rewards == 0 and not quest.chooseItemReward,
    "Engine Parts grants only 75 Mechanics XP")
check(returnQuest.type == "talk" and returnQuest.npcID == "carlos-oliveira" and returnQuest.targetCount == 1
    and returnQuest.sequenceID == category and returnQuest.prerequisiteMissionID == questID,
    "the follow-up is a conversation with Carlos in the same category")
local keyTypes = {}
for _, vehicle in ipairs({ "SmallCar", "CarNormal", "PickUpTruck", "OffRoad", "SportsCar" }) do
    keyTypes[#keyTypes + 1] = "ApocBRCarKeys.SpawnKey_" .. vehicle
end
local validItems = { ["Base.EngineParts"] = true, ["Base.Wrench"] = true }
for _, itemType in ipairs(keyTypes) do
    validItems[itemType] = true
end
TM42.isValidItemType = function(itemType) return validItems[itemType] == true end
check(returnQuest.chooseItemReward and #TM42.getMissionRewards(returnQuest) == 5, "the return reward picker has five choices")
for index, itemType in ipairs(keyTypes) do
    local granted = TM42.resolvePersonalMissionRewards(returnQuest, itemType)
    check(returnQuest.rewards[index].type == itemType and #granted == 1
        and granted[1].type == itemType and granted[1].count == 1, "each option resolves only its configured key")
end
check(not TM42.resolvePersonalMissionRewards(returnQuest), "a new claim requires a selection")
check(not TM42.resolvePersonalMissionRewards(returnQuest, "Base.Wrench"), "a choice outside the quest is rejected")
check(not TM42.resolvePersonalMissionRewards(returnQuest, { type = keyTypes[1], count = 5 }), "clients cannot supply reward records")
validItems[keyTypes[5]] = nil
check(#TM42.getMissionRewards(returnQuest) == 4 and not TM42.resolvePersonalMissionRewards(returnQuest, keyTypes[5]),
    "unavailable items cannot appear in the picker or be claimed")
validItems[keyTypes[5]] = true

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
check(TM42.getMissionDiscoveryState(modData, returnQuest) == "unknown" and not TM42.isMissionUnlocked(modData, returnQuest),
    "the Carlos follow-up stays as ??? after only the first quest is discovered")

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
local claimFixture = A.gather({
    id = "fixture_workshop_key_claim", category = category, hidden = false, item = "Base.EngineParts",
    count = 1, exact = true, chooseItemReward = true, rewards = returnQuest.rewards
})
check(TM42.API.registerQuestPack("fixture", { visible, claimFixture }), "an additional pack can register separately")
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
local ordinary = TM42.resolvePersonalMissionRewards(sibling)
check(#ordinary == 1 and ordinary[1].type == "Base.Wrench", "quests without item selection still grant their rewards")

local catalog = TM42.MissionCatalog
TM42.isValidPerkId = function(id) return id == "Mechanics" end
local edited = catalog.getEditableDefinition(quest)
edited.title = "Edited"
edited.hidden = nil -- The current editor does not submit the Lua-only setting.
local override = assert(catalog.sanitizeMission(edited, quest, questID))
check(TM42.applyRuntimeMissionCatalog({ missions = { override } }, true)
    and TM42.getMissionById(questID).title == "Edited" and TM42.getMissionById(questID).hidden,
    "saved overrides still apply over file quests and preserve their discovery settings")
local legacy = catalog.getEditableDefinition(quest)
legacy.title = "Saved with the original key reward"
legacy.rewardRevision = nil
legacy.chooseItemReward = true
legacy.rewards = returnQuest.rewards
legacy.xpPerk, legacy.xpAmount = nil, nil
check(TM42.applyRuntimeMissionCatalog({ missions = { legacy } }, true), "existing world overrides load")
local upgraded = TM42.getMissionById(questID)
check(upgraded.title == legacy.title and not upgraded.chooseItemReward and #TM42.getMissionRewards(upgraded) == 0
    and upgraded.xpPerk == "Mechanics" and upgraded.xpAmount == 75,
    "legacy editor key rewards are replaced by XP while the edited title is kept")
local talkEdit = catalog.getEditableDefinition(returnQuest)
talkEdit.npcID = "invalid npc"
local invalidTalk, npcError = catalog.sanitizeMission(talkEdit, returnQuest, returnID)
check(not invalidTalk and npcError == "invalid_npc_id", "the editor rejects an invalid NPC ID")
talkEdit.npcID = returnQuest.npcID
local talkOverride = assert(catalog.sanitizeMission(talkEdit, returnQuest, returnID))
check(talkOverride.npcID == returnQuest.npcID and talkOverride.npcName == returnQuest.npcName
    and talkOverride.targetCount == 1 and talkOverride.discoverOnPrerequisite and talkOverride.chooseItemReward,
    "the editor preserves the NPC target, automatic discovery, and item selection")
check(TM42.applyRuntimeMissionCatalog({ missions = { legacy, talkOverride } }, true)
    and TM42.getMissionById(returnID).npcID == returnQuest.npcID, "the NPC target survives a catalog rebuild")

local server, client = true, false
function isServer() return server end
function isClient() return client end
function getPlayer() return player end
function getPlayerByOnlineID(id) return id == 5 and player or nil end
function getTimestampMs() return 100000 end
function getText(key) return getTextOrNull(key) or key end
function player:getOnlineID() return 5 end
function player:getUsername() return "mechanic" end
function player:getModData() return modData end
function player:getZombieKills() return 0 end
function player:getHoursSurvived() return 0 end
function player:isLocalPlayer() return true end
function player:isDead() return false end
function instanceof(object, name) return object == player and name == "IsoPlayer" end

local stores = {}
ModData = { getOrCreate = function(key)
    stores[key] = stores[key] or {}
    return stores[key]
end }

local handlers = {}
Events = setmetatable({}, { __index = function(events, name)
    local event = { Add = function(fn) handlers[name] = handlers[name] or {}; table.insert(handlers[name], fn) end }
    events[name] = event
    return event
end })

local response, lastSync, npcPackets
function sendServerCommand(target, module, name, args)
    assert(target == player)
    if module == "ApocExtractionMapUtils" then
        npcPackets[name] = args
        return
    end
    assert(module == TM42.Module)
    if name == "MissionRejected" or name == "MissionSuccess" then
        response = { name = name, reason = args.reason }
    elseif name == "SyncData" then
        lastSync = args
    end
end

package.loaded.TM42_WalletRewards = {}
require "TM42_Server"
local grants, failDelivery = {}, true
local serverXp, soloXp = 0, 0
TM42.applyXpServer = function(actor, perk, amount)
    check(actor == player and perk == "Mechanics" and amount == 75, "MP grants 75 Mechanics XP")
    serverXp = serverXp + amount
    return { delta = amount, after = serverXp }
end
TM42.giveRewardToInventory = function(actor, itemType, count)
    check(actor == player and count == 1, "the server delivers a single item")
    if failDelivery then return false, false, 0 end
    grants[#grants + 1] = itemType
    return true, true, 1
end
local function request(name, missionID, choice)
    response = nil
    handlers.OnClientCommand[1](TM42.Module, name, player, { missionID = missionID, rewardChoice = choice })
end
check(TM42.API.unlockMission(player, questID), "server unlocks the quest")
request("AcceptMission", returnID)
check(not TM42.isMissionActive(returnID, modData), "server rejects acceptance of the undisclosed follow-up")
request("AcceptMission", questID)
check(TM42.isMissionActive(questID, modData), "server accepts the Workshop quest")
check(TM42.getMissionDiscoveryState(modData, returnQuest) == "unknown", "holding enough parts does not reveal the follow-up")
request("CompleteMission", questID)
check(response and response.name == "MissionSuccess" and serverXp == 75 and #grants == 0 and owned == 10,
    "server completes Engine Parts with XP, no keys, and no item consumption")
local clientData = { [TM42.Keys.discoveries] = lastSync.discoveries }
TM42.replaceCompletedHistory(clientData, lastSync.completed, lastSync.resetAt)
check(TM42.getMissionDiscoveryState(clientData, returnQuest) == "open" and TM42.isMissionUnlocked(clientData, returnQuest),
    "the server completion packet reveals and unlocks the Carlos follow-up for the client")
request("CompleteMission", questID)
check(serverXp == 75, "the XP reward is granted only once")
request("AcceptMission", returnID)
check(TM42.isMissionActive(returnID, modData), "server accepts the revealed follow-up")
request("CompleteMission", returnID, keyTypes[1])
check(response and response.reason == "npc_required" and #grants == 0 and TM42.isMissionActive(returnID, modData),
    "the quest log cannot claim an NPC reward")
handlers.OnClientCommand[1](TM42.Module, "SaveMissionState", player, {
    state = { { missionID = returnID, progress = 1, talkNpcID = returnQuest.npcID } }
})
check(not TM42.isMissionReady(player, returnQuest, modData), "client snapshots cannot forge a completed conversation")

request("AcceptMission", claimFixture.id)
request("CompleteMission", claimFixture.id)
check(response and response.reason == "invalid_reward_choice" and #grants == 0, "server refuses an absent selection")
request("CompleteMission", claimFixture.id, "Base.Wrench")
check(response and response.reason == "invalid_reward_choice" and TM42.isMissionActive(claimFixture.id, modData),
    "server rejects an unknown choice without completing the mission")
request("CompleteMission", claimFixture.id, keyTypes[3])
check(response and response.reason == "reward_delivery_pending" and modData[TM42.Keys.pendingRewardClaims][claimFixture.id],
    "a validated selection is saved when delivery fails")
failDelivery = false
request("CompleteMission", claimFixture.id, keyTypes[4])
check(response and response.name == "MissionSuccess" and #grants == 1 and grants[1] == keyTypes[3],
    "a retry completes using the original key even if it requests a different one")
request("CompleteMission", claimFixture.id, keyTypes[4])
check(#grants == 1 and owned == 10, "repeat completion grants nothing and engine parts are kept")

local npcLua = "ApocalipseBR-ExtractionMapUtils/common/media/lua/"
package.path = npcLua .. "server/?.lua;" .. npcLua .. "shared/?.lua;" .. package.path
local npcKey, token, near, databaseSelections = "guide", 40, true, 0
local npcID = 900
local dialogue = {
    schema = 2, id = "existing_dialogue", revision = 1, entryNode = "root", rootNode = "root", locale = "EN",
    nodes = { root = { id = "root", text = { title = "Hello" }, options = { { id = "hello", title = "Hello" } } } }
}
local now = 1000
function getTimestampMs() return now end
npcPackets = {}
ApocBRHumanAPI = {
    dialogues = function() return { database = true, ready = true } end,
    roster = function() return {} end,
    dialogueBegin = function(_, id) return { id = id, token = token, key = npcKey } end,
    arrive = function(_, id, receivedToken) return near and id == npcID and receivedToken == token end,
    dialogueView = function() return dialogue end,
    dialogueSelect = function(_, _, _, _, _, option, sequence)
        check(option == "hello", "only the existing option reaches the database dialogue graph")
        databaseSelections = databaseSelections + 1
        return { option = option, sequence = sequence, dialogue = dialogue }
    end,
    finish = function(actor, id, closedToken)
        for _, callback in ipairs(handlers.OnApocBRHumanDialogueClosed or {}) do
            callback(actor, { id = id, token = closedToken })
        end
        return true
    end
}
require "ApocExtractionMapUtils_HumanDialogsServer"
handlers.OnTick[#handlers.OnTick]()
local function npcCommand(command, args)
    now = now + 700
    for _, callback in ipairs(handlers.OnClientCommand) do
        callback("ApocExtractionMapUtils", "Human" .. command, player, args)
    end
end
local function beginConversation()
    token = token + 1
    npcPackets.HumanQuestRewards = nil
    npcCommand("Begin", { id = npcID, request = token, dialogueRevision = 1, node = "root", option = "hello" })
end
local function requestKey(receivedToken, key)
    npcCommand("QuestClaim", { id = npcID, token = receivedToken, missionID = returnID, rewardChoice = key })
end
check(TM42.API.unlockMission(player, meetID), "the introduction can be discovered alongside existing progress")
request("AcceptMission", meetID)
check(TM42.isMissionActive(meetID, modData), "Carlos's introduction is active before dialogue")
beginConversation()
npcCommand("Arrive", { id = npcID, token = token })
check(not lastSync.completed[meetID] and not TM42.isMissionReady(player, returnQuest, modData)
    and not npcPackets.HumanQuestRewards, "talking to another NPC does not progress either Carlos quest")
npcCommand("Close", { id = npcID, token = token })
npcKey = returnQuest.npcID
beginConversation()
requestKey(token, keyTypes[1])
check(#grants == 1 and not npcPackets.HumanQuestRewards, "reservation alone offers and pays nothing")
npcCommand("Arrive", { id = npcID, token = token })
check(npcPackets.HumanQuestRewards.rewards[1].missionID == returnID and TM42.isMissionReady(player, returnQuest, modData),
    "validated Carlos conversation completes the objective and offers the quest claim")
check(lastSync.completed[meetID] and not TM42.isMissionActive(meetID, modData)
    and #npcPackets.HumanQuestRewards.rewards == 1,
    "the same dialogue session auto-completes the introduction and offers only the existing key claim")
TM42.applyMissionState(player, clientData, lastSync.state)
check(TM42.getMissionProgressValue(player, returnQuest, clientData) == 1, "the client receives the completed objective")
npcCommand("Close", { id = npcID, token = token })
handlers.OnClientCommand[1](TM42.Module, "SaveMissionState", player, { state = { { missionID = returnID, progress = 0 } } })
check(TM42.API.npcQuestRewards(player, npcKey)[1].missionID == returnID, "a stale client save cannot reset server-confirmed progress")
requestKey(token, keyTypes[1])
check(#grants == 1, "an old dialogue token cannot deliver a key")
beginConversation()
npcCommand("Arrive", { id = npcID, token = token })
check(npcPackets.HumanQuestRewards.rewards[1].missionID == returnID, "reopening dialogue offers the unclaimed reward")
local selectionsBeforeClaim = databaseSelections
request("CompleteMission", returnID, keyTypes[1])
check(response.reason == "npc_required" and #grants == 1, "the completed objective still requires the NPC to claim")
near = false
requestKey(token, keyTypes[1])
check(#grants == 1 and npcPackets.HumanRejected.error == "unavailable", "claim rechecks native range and closes the invalid session")
near = true
beginConversation()
npcCommand("Arrive", { id = npcID, token = token })
requestKey(token, "Base.Wrench")
check(response.reason == "invalid_reward_choice" and #grants == 1, "the NPC route rejects items outside the five choices")
failDelivery = true
requestKey(token, keyTypes[5])
check(response.reason == "reward_delivery_pending" and npcPackets.HumanQuestRewards.rewards[1].pending,
    "a failed delivery keeps the selected key and offers a retry")
failDelivery = false
requestKey(token, nil)
check(response.name == "MissionSuccess" and #grants == 2 and grants[2] == keyTypes[5]
    and #npcPackets.HumanQuestRewards.rewards == 0, "retry delivers the selected key once and clears the dynamic option")
requestKey(token, keyTypes[3])
check(#grants == 2 and databaseSelections == selectionsBeforeClaim + 1, "reward requests neither duplicate grants nor select DB options")

local grantsBeforeSolo = #grants
server = false
stores = {}
modData = { [TM42.Keys.discoveries] = { missions = { [questID] = true }, sequences = { [category] = true } } }
require "TM42_Logic"
TM42.deliverXp = function(actor, perk, amount)
    check(actor == player and perk == "Mechanics" and amount == 75, "SP grants 75 Mechanics XP")
    soloXp = soloXp + amount
end
check(TM42.AcceptMission(questID) ~= false and TM42.isMissionActive(questID, modData),
    "solo play can accept the Workshop quest")
TM42.ClaimReward(questID)
check(not TM42.isMissionActive(questID, modData) and #grants == grantsBeforeSolo and soloXp == 75 and owned == 10,
    "solo play awards XP and keeps the parts")
check(TM42.AcceptMission(returnID) ~= false and TM42.isMissionActive(returnID, modData),
    "solo play can accept the Carlos follow-up after claiming XP")
TM42.ClaimReward(returnID, keyTypes[2])
check(TM42.isMissionActive(returnID, modData) and #grants == grantsBeforeSolo, "solo play requires the server NPC integration for the reward")
TM42.AcceptMission(claimFixture.id)
TM42.ClaimReward(claimFixture.id)
check(TM42.isMissionActive(claimFixture.id, modData) and #grants == grantsBeforeSolo, "solo play rejects a claim without a selection")
TM42.ClaimReward(claimFixture.id, keyTypes[2])
check(not TM42.isMissionActive(claimFixture.id, modData) and #grants == grantsBeforeSolo + 1 and grants[#grants] == keyTypes[2],
    "solo play delivers only the selected key")

local panel = {}
function panel:derive() return setmetatable({}, { __index = self }) end
function panel:new(_, _, width, height, title, target, callback)
    return { width = width, height = height, title = title, target = target, callback = callback, initialise = panel.initialise, instantiate = panel.instantiate }
end
function panel:initialise() end
function panel:instantiate() end
function panel:addChild() end
function panel:setVisible() end
function panel:removeFromUIManager() end
function panel:addToUIManager() end
function panel:setAlwaysOnTop() end
function panel:bringToTop() end
ISPanel, ISButton, ISCollapsableWindowJoypad, ISScrollingListBox = panel, panel, panel, panel
for _, name in ipairs({ "ISScrollingListBox", "ISPanel", "ISButton", "ISLabel", "ISTextEntryBox" }) do
    package.loaded["ISUI/" .. name] = panel
end
package.loaded.TM42_Joypad = {}
UIFont = { Small = 1, Medium = 2, Large = 3 }
function getTextManager() return { getFontHeight = function() return 16 end } end
function getCore() return { getScreenWidth = function() return 1280 end, getScreenHeight = function() return 720 end } end

require "TM42_UI"
local chosenMission, chosenItem
TM42.ClaimReward = function() error("NPC reward must use the conversation callback") end
local box = TM42.openMissionReward(returnQuest, false, function(id, itemType) chosenMission, chosenItem = id, itemType end)
box:createChildren()
check(#box.choiceButtons == 5, "the reused picker creates five buttons")
for index, button in ipairs(box.choiceButtons) do
    button.callback(button.target)
    check(chosenMission == returnID and chosenItem == keyTypes[index], "each button passes its own item type")
end
print("Passed " .. checks .. " ApocBR quest pack checks.")
