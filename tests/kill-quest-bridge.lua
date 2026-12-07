package.path = "ApocalipseBR-ExtractionMapUtils/common/media/lua/server/?.lua;" .. package.path
package.path = "ApocalipseBR-ExtractionMapUtils/common/media/lua/client/?.lua;" .. package.path
local function event()
    local e = {}
    function e.Add(fn) e.fire = fn end
    return e
end
Events = { OnZombieCreate = event(), OnZombieDead = event(), OnTick = event(), OnServerCommand = event() }
function isServer() return true end
function isClient() return true end
local handlers = {}
package.loaded.ApocExtractionMapUtils_HumanActions = { registerAction = function(id, handler) handlers[id] = handler end }
local player = { getOnlineID = function() return 1 end }
local zombie, created, died, pending, paid, command = {}, nil, nil, nil, nil, nil
function sendServerCommand(recipient, module, name, args)
    assert(recipient == player)
    command = { module, name, args }
end
ApocBRHumanAPI = {
    killQuestAction = function(actor, npc, token, verb)
        assert(actor == player and npc == 769 and token == 42 and verb == "accept")
        return true
    end,
    killQuestZombieCreated = function(value) created = value end,
    killQuestZombieDied = function(value) died = value end,
    killQuestPoll = function(enabled)
        assert(enabled == true)
        local result = pending
        pending = nil
        return result
    end,
    killQuestPaid = function(run, receipt) paid = { run, receipt } end,
}
local callback, body
ApocBrApiBridge = {
    CHARACTER_CREDIT = "credit",
    isEnabled = function() return true end,
    request = function(endpoint, params, done)
        assert(endpoint == "credit")
        body, callback = params, done
        return "request"
    end,
}
require "ApocExtractionMapUtils_KillQuestsServer"
local result = handlers["quest.accept"]({ player = player, npcId = 769, token = 42, responsePrefix = "quest.kill" })
assert(result.success and result.responsePool == "quest.kill.queued")
assert(handlers["quest.status"] and handlers["quest.turn_in"])
Events.OnZombieCreate.fire(zombie)
Events.OnZombieDead.fire(zombie)
assert(created == zombie and died == zombie)
pending = { player = player, state = "active", kills = 25, target = 500 }
Events.OnTick.fire()
assert(command[1] == "ApocNpcKillQuest" and command[3].recipient == 1 and command[3].kills == 25)
pending = { payout = "opaque", character = "life", steam = "76561198000000001", sourceServerId = 2, credits = 25 }
Events.OnTick.fire()
assert(body:find('"idempotencyKey":"npc-quest:opaque"', 1, true))
callback({ requestId = "request", ok = true, idempotencyKey = "different", transactionId = "settled" })
assert(not paid)
callback({ requestId = "request", ok = true, idempotencyKey = "npc-quest:opaque", transactionId = "settled" })
assert(paid[1] == "opaque" and paid[2] == "settled")
local message
HaloTextHelper = { addText = function(recipient, text) assert(recipient == player); message = text end }
function getNumActivePlayers() return 1 end
function getSpecificPlayer() return player end
function getText(key, count, target) return key .. ":" .. count .. "/" .. target end
require "ApocExtractionMapUtils_KillQuestsClient"
Events.OnServerCommand.fire(command[1], command[2], { recipient = 2, state = "active" })
assert(not message)
Events.OnServerCommand.fire(command[1], command[2], command[3])
assert(message:match("KillQuestActive:25/500$"))
print("PASS: quest dialogue, kill hooks, scoped progress, and wallet receipt bridge")
