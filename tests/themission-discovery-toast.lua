local lua = "themission/42/media/lua/"
package.path = lua .. "shared/?.lua;" .. lua .. "server/?.lua;" .. lua .. "client/?.lua;"
    .. "apocbrquests/42/media/lua/shared/?.lua;" .. package.path

local checks = 0
local function check(value, message)
    checks = checks + 1
    assert(value, message)
end

local server = true
local now = 1000
local modData = {}
local player = {
    getZombieKills = function() return 0 end,
    getHoursSurvived = function() return 0 end,
    getOnlineID = function() return 5 end,
    getUsername = function() return "discoverer" end,
    getModData = function() return modData end,
    isLocalPlayer = function() return true end
}
function isServer() return server end
function isClient() return not server end
function getPlayer() return player end
function getPlayerByOnlineID(id) return id == 5 and player or nil end
function instanceof(object, name) return object == player and name == "IsoPlayer" end
function getRealTimestamp() return 100 end
function getTimestampMs() return now end
function getPlayerScreenWidth() return 1280 end
function getPlayerScreenHeight() return 720 end

local stores = {}
ModData = { getOrCreate = function(key)
    stores[key] = stores[key] or {}
    return stores[key]
end }

local eventHandlers = {}
Events = setmetatable({}, { __index = function(events, name)
    eventHandlers[name] = {}
    local event = { Add = function(fn) table.insert(eventHandlers[name], fn) end }
    events[name] = event
    return event
end })

local packets = {}
function sendServerCommand(target, module, command, args)
    if command == "SyncData" then
        check(target == player and module == TM42.Module, "mission state sync targets the discovering player")
        packets[#packets + 1] = args
    end
end
function sendClientCommand() end

package.loaded.TM42_WalletRewards = {}
require "TM42_Server"
require "ApocBRQuests"

local questID = "apocbrquests_engine_parts"
local quest = assert(TM42.getMissionById(questID))
local secondID = "fixture_second_discovery"
local thirdID = "fixture_live_discovery"
local a = TM42.MissionAuthoring
check(TM42.API.registerQuestPack("fixture_notices", { a.gather({
    id = secondID, category = quest.sequenceID, hidden = true, title = "Second test quest",
    item = "Base.EngineParts", count = 1, rewards = { a.rewardItem("Base.Wrench", 1) }
}), a.gather({
    id = thirdID, category = quest.sequenceID, hidden = true, title = "Live test quest",
    item = "Base.EngineParts", count = 1, rewards = { a.rewardItem("Base.Wrench", 1) }
}) }), "fixture registers two more hidden quests in the same trail")

local ok, changed = TM42.API.unlockMission(player, questID)
check(ok and changed and packets[1].discoveredMissionID == questID
    and packets[1].discoveries.missions[questID], "first unlock sends its ID alongside the authoritative state")
modData[TM42.Keys.discoveries] = nil
ok, changed = TM42.API.unlockMission(player, questID)
local repeatSync = assert(packets[2])
check(ok and not changed and not repeatSync.discoveredMissionID
    and repeatSync.discoveries.missions[questID]
    and TM42.getMissionDiscoveryState(modData, quest) == "open",
    "repeated unlock repairs stale player discovery and sends a quiet resync")
ok, changed = TM42.API.unlockMission(player, secondID)
check(ok and changed and packets[3].discoveredMissionID == secondID,
    "another unlock in the same category produces its own notice")
eventHandlers.OnClientCommand[1](TM42.Module, "RequestSync", player, {})
local baseline = assert(packets[4])
check(baseline.discoveredMissionID == nil and baseline.discoveries.missions[questID]
    and baseline.discoveries.missions[secondID], "the normal sync carries history with no transient notice")

ok, changed = TM42.API.unlockMission(player, thirdID)
check(ok and changed and packets[5].discoveredMissionID == thirdID, "a later unlock sends a new notice")
ok, changed = TM42.API.unlockMission(player, questID)
local liveRepeat = assert(packets[6])
check(ok and not changed and not liveRepeat.discoveredMissionID, "a later repeat still succeeds quietly")
local catalog = TM42.MissionCatalog.getPersistentSnapshot()
server = false
modData = {}

local panel = {}
function panel:derive()
    return setmetatable({}, { __index = self })
end
function panel:new()
    return {}
end
function panel:initialise() end
function panel:addToUIManager() end
function panel:removeFromUIManager() end
function panel:setAlwaysOnTop() end
function panel:update() end
ISPanel, ISButton, ISCollapsableWindowJoypad, ISScrollingListBox = panel, panel, panel, panel
for _, name in ipairs({ "ISScrollingListBox", "ISPanel", "ISButton", "ISLabel", "ISTextEntryBox" }) do
    package.loaded["ISUI/" .. name] = panel
end
package.loaded.TM42_Joypad = {}
UIFont = { Small = 1, Medium = 2, Large = 3 }
function getTextManager() return { getFontHeight = function() return 16 end } end
unpack = table.unpack
local titleKey = quest.title
function getTextOrNull(key)
    if key == titleKey then return "Localized workshop quest" end
end
function getText(key)
    if key == "IGUI_TM42_UI_Toast_Discovered" then return "New quest discovered!" end
    return getTextOrNull(key) or key
end

require "TM42_Logic"
require "TM42_UI"
TM42.refreshUIState = function() end -- The quest journal and HUD widgets use Java UI objects.

local receive = eventHandlers.OnServerCommand[1]
local createPlayer = eventHandlers.OnCreatePlayer[1]
local function receiveSync(args) receive(TM42.Module, "SyncData", args) end

receiveSync(packets[1])
receiveSync(repeatSync)
receiveSync(packets[3])
receiveSync(baseline)
check(TM42_Toast.instance == nil, "discovery notices wait for the mission catalog")
receive(TM42.Module, "MissionCatalogSync", { catalog = catalog })
local toast = assert(TM42_Toast.instance)
check(toast.title == "New quest discovered!" and toast.subtitle == "Localized workshop quest",
    "discovery toast uses the translated heading and mission title")
check(TM42.getMissionDiscoveryState(modData, quest) == "open" and #TM42_Toast.queue == 1,
    "catalog catch-up applies the latest state and displays each pending discovery")
receiveSync(packets[3])
receiveSync(baseline)
check(TM42_Toast.instance == toast and #TM42_Toast.queue == 1, "stale and repeated syncs do not replay notices")

local selectedID, selectedCategory
TM42_Window.instance = {
    javaObject = true,
    selectMission = function(self, id, category) selectedID, selectedCategory = id, category end,
    bringToTop = function() end
}
toast:onMouseUp(0, 0)
check(selectedID == questID and selectedCategory == "seq:" .. quest.sequenceID,
    "clicking the discovery opens the quest in its trail")
check(TM42_Toast.instance.mission.id == secondID, "queued discoveries display in order")
TM42_Toast.show(quest)
now = now + 5000
TM42_Toast.instance:update()
check(TM42_Toast.instance.title == "Mission complete", "a discovery expires and advances to the existing reward toast")
TM42_Toast.instance:onMouseUp(0, 0)
check(selectedID == questID and selectedCategory == "__tm42_active", "reward toast still opens the active quest")

createPlayer(0, player)
receive(TM42.Module, "MissionCatalogSync", { catalog = catalog })
receiveSync(baseline)
check(TM42_Toast.instance == nil and #TM42_Toast.queue == 0, "reconnect restores discoveries silently")

receiveSync(packets[5])
check(TM42_Toast.instance and TM42_Toast.instance.mission.id == thirdID
    and TM42.isMissionUnlocked(modData, TM42.getMissionById(thirdID)), "live discovery shows as soon as its state is applied")
receiveSync(packets[5])
check(#TM42_Toast.queue == 0, "replaying a live discovery revision cannot queue a duplicate")

local liveToast = TM42_Toast.instance
modData[TM42.Keys.discoveries] = nil
receiveSync(liveRepeat)
check(TM42.isMissionUnlocked(modData, quest) and TM42_Toast.instance == liveToast and #TM42_Toast.queue == 0,
    "another conversation repairs stale client discovery without queuing another toast")

print("Passed " .. checks .. " TheMission discovery toast checks.")
