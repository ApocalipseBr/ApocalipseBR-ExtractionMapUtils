local missionLua = "themission/42/media/lua/"
local itemsLua = "apocbrquests/42/media/lua/"
package.path = missionLua .. "shared/?.lua;" .. missionLua .. "server/?.lua;"
    .. itemsLua .. "shared/?.lua;" .. itemsLua .. "server/?.lua;"
    .. itemsLua .. "client/?.lua;" .. package.path

local questID = "apocbrquests_meet_carlos"
local enginePartsID = "apocbrquests_engine_parts"
local noteType = "ApocBRQuests.WorkshopNote"
local tagType = "ApocBRQuests.WorkshopTag"
local server, now = true, 0
local players, packets = {}, {}

local function newPlayer(id)
    local methods = {}
    function methods:getItemWithIDRecursiv(itemID) return self[itemID] end
    function methods:getFirstTypeRecurse(itemType)
        for _, item in pairs(self) do
            if item:getFullType() == itemType then return item end
        end
    end
    local data, inventory = {}, setmetatable({}, { __index = methods })
    local player = {
        getInventory = function() return inventory end,
        getModData = function() return data end,
        getOnlineID = function() return id end,
        getUsername = function() return "looter-" .. id end,
        getZombieKills = function() return 0 end,
        getHoursSurvived = function() return 0 end,
        isDead = function(self) return self.dead == true end,
    }
    players[id] = player
    return player, inventory
end

local function newItem(id, itemType, inventory)
    return {
        getID = function() return id end,
        getFullType = function() return itemType end,
        getOutermostContainer = function() return inventory end,
    }
end

local reader, readerInventory = newPlayer(1)
local looter, looterInventory = newPlayer(2)
function isServer() return server end
function isClient() return not server end
function getPlayerByOnlineID(id) return players[id] end
function getSpecificPlayer(index) return players[index + 1] end
function getTimestampMs() return now end
function getRealTimestamp() return 100 end
function getText(key) return key end
function instanceof(object, name)
    return name == "IsoPlayer" and object.getOnlineID and players[object:getOnlineID()] == object
end
function getOnlinePlayers()
    return { size = function() return #players end, get = function(_, i) return players[i + 1] end }
end
function sendServerCommand(target, module, command, args)
    if module == TM42.Module and command == "SyncData" then
        packets[#packets + 1] = { target = target, data = args }
    end
end

local stores, handlers = {}, {}
ModData = { getOrCreate = function(key)
    stores[key] = stores[key] or {}
    return stores[key]
end }
Events = setmetatable({}, { __index = function(events, name)
    local callbacks = {}
    handlers[name] = callbacks
    local event = { Add = function(fn) callbacks[#callbacks + 1] = fn end }
    events[name] = event
    return event
end })

package.loaded.TM42_WalletRewards = {}
require "TM42_Server"
require "ApocBRQuests"
require "ApocBRQuestItemsServer"
local quest = assert(TM42.getMissionById(questID))
local engineParts = assert(TM42.getMissionById(enginePartsID))
assert(quest.type == "talk" and quest.npcID == "carlos-oliveira" and quest.hidden,
    "the clues target a hidden introductory conversation with Carlos")
assert(TM42.MissionCatalog.sanitizeMission(TM42.MissionCatalog.getEditableDefinition(quest), quest, questID),
    "the rewardless talk quest can be saved in the mission editor")
local itemsTick = handlers.OnTick[#handlers.OnTick]
local onCommand = handlers.OnClientCommand[#handlers.OnClientCommand]
local onZombieDead = handlers.OnZombieDead[#handlers.OnZombieDead]

local note = newItem(101, noteType, readerInventory)
local tag = newItem(102, tagType, looterInventory)
readerInventory[101] = note
readerInventory[200] = newItem(200, "Base.SheetPaper2", readerInventory)
local function read(player, id)
    onCommand("ApocBRQuestItems", "ReadClue", player, { itemID = id, missionID = "untrusted" })
end

itemsTick()
assert(#packets == 0, "acquiring the note alone must leave the quest hidden")
read(looter, 101)
read(reader, 200)
read(reader, 101.5)
read(reader, "101")
read(reader, math.huge)
assert(#packets == 0, "reject foreign items, ordinary paper and malformed IDs")

server = false
ISInventoryPane = { getActualItems = function(selection) return selection.items end }
package.loaded["ISUI/ISInventoryPane"] = ISInventoryPane
local sent
function sendClientCommand(player, module, command, args)
    sent = { player, module, command, args }
end
require "ApocBRQuestItemsClient"
local menu = handlers.OnFillInventoryObjectContextMenu[1]
local options = {}
local context = { addOption = function(_, ...) options[#options + 1] = { ... } end }
menu(0, context, { items = { readerInventory[200], tag } })
menu(1, context, { items = { note } })
assert(#options == 0, "the action is absent for ordinary, pickup and unowned clues")
menu(0, context, { items = { note, note } })
assert(#options == 1 and options[1][1] == "IGUI_ApocBRQuests_ReadClue", "show one localized read action")
options[1][3](options[1][2], options[1][4])
assert(sent and sent[1] == reader and sent[4].itemID == 101 and sent[4].missionID == nil,
    "reading sends only the owned item ID for the local player")

server = true
readerInventory[101] = nil
onCommand(sent[2], sent[3], sent[1], sent[4])
assert(#packets == 0, "server rechecks possession after the menu closes")
readerInventory[101] = note
onCommand(sent[2], sent[3], sent[1], sent[4])
assert(#packets == 1 and packets[1].target == reader and packets[1].data.discoveredMissionID == questID
    and TM42.getMissionDiscoveryState(reader:getModData(), quest) == "open",
    "the real TheMission API discovers the configured quest for the reader")
read(reader, 101)
assert(#packets == 1 and readerInventory[101] == note, "repeated reads do not notify or consume the clue")
menu(0, context, { items = { note } })
assert(#options == 1, "the read action is hidden after discovery")

looterInventory[102] = tag
read(looter, 102)
assert(#packets == 1, "pickup clues cannot be activated through the read command")
now = 250
looter.dead = true
itemsTick()
assert(#packets == 1, "dead players cannot discover quests")
now = 500
looter.dead = false
itemsTick()
assert(#packets == 2 and packets[2].target == looter and packets[2].data.discoveredMissionID == questID
    and TM42.getMissionDiscoveryState(looter:getModData(), quest) == "open",
    "server-recognized inventory acquisition discovers the quest without a client command")
now = 750
itemsTick()
assert(#packets == 2 and looterInventory[102] == tag, "pickup discovery retains the clue and syncs once")

local readerData = reader:getModData()
assert(not TM42.isMissionUnlocked(readerData, engineParts), "the clues only discover Meet Carlos")
TM42.API.npcQuestRewards(reader, quest.npcID, true)
assert(not TM42.isMissionCompleted(readerData, questID), "discovery alone does not accept the quest")
local missionCommand = handlers.OnClientCommand[1]
missionCommand(TM42.Module, "AcceptMission", reader, { missionID = questID })
assert(TM42.isMissionActive(questID, readerData), "the discovered introduction can be accepted")
missionCommand(TM42.Module, "CompleteMission", reader, { missionID = questID })
TM42.API.npcQuestRewards(reader, "other-survivor", true)
TM42.API.npcQuestRewards(reader, quest.npcID)
assert(not TM42.isMissionCompleted(readerData, questID),
    "only a server-confirmed conversation opening with Carlos can finish the quest")
local claims = TM42.API.npcQuestRewards(reader, quest.npcID, true)
assert(#claims == 0 and packets[#packets].data.completed[questID]
    and not TM42.isMissionActive(questID, readerData), "talking with Carlos finishes the quest without a claim")
local syncCount = #packets
TM42.API.npcQuestRewards(reader, quest.npcID, true)
assert(#packets == syncCount, "reopening the conversation does not complete the quest twice")
assert(not TM42.isMissionUnlocked(readerData, engineParts), "meeting Carlos leaves Engine Parts for his dialogue offer")
assert(TM42.API.unlockMission(reader, enginePartsID) and TM42.isMissionUnlocked(readerData, engineParts),
    "the existing dialogue unlock can still discover Engine Parts")

local roll, rolls = 0, 0
function ZombRand(max)
    assert(max == 10000)
    rolls = rolls + 1
    return roll
end
local function zombieKilledBy(killer)
    local drops, data = {}, {}
    local inventory = { AddItem = function(_, itemType) drops[#drops + 1] = itemType end }
    return {
        getInventory = function() return inventory end,
        getAttackedBy = function() return killer end,
        getModData = function() return data end,
    }, drops
end

local corpse, drops = zombieKilledBy(reader)
onZombieDead(corpse)
onZombieDead(corpse)
assert(rolls == 1 and #drops == 1 and drops[1] == noteType, "player kill can drop one note")
roll = 50
corpse, drops = zombieKilledBy(looter)
onZombieDead(corpse)
assert(#drops == 1 and drops[1] == tagType, "the second drop interval yields a tag")
roll = 100
corpse, drops = zombieKilledBy(looter)
onZombieDead(corpse)
onZombieDead(corpse)
assert(rolls == 3 and #drops == 0, "failed rolls also run once per kill")
corpse, drops = zombieKilledBy(nil)
onZombieDead(corpse)
assert(rolls == 3 and #drops == 0, "unattributed kills do not roll")
local getMissionById = TM42.getMissionById
TM42.getMissionById = function() return nil end
roll = 0
corpse, drops = zombieKilledBy(reader)
onZombieDead(corpse)
assert(rolls == 4 and #drops == 0, "an unavailable quest does not generate clues")
TM42.getMissionById = getMissionById

print("apocbr-quest-items: passed")
