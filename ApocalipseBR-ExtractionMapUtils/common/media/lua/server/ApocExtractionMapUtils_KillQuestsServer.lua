if not isServer() then return end
local Dialogue = require "ApocExtractionMapUtils_HumanActions"

local function register(action)
    Dialogue.registerAction("quest." .. action, function(context)
        local api = ApocBRHumanAPI
        local queued = api and api.killQuestAction and api.killQuestAction(context.player, context.npcId, context.token, action)
        return { success = queued == true, responsePool = context.responsePrefix .. (queued and ".queued" or ".unavailable") }
    end)
end
register("accept")
register("status")
register("turn_in")

local function requestCredit(bridge, data)
    local key = "npc-quest:" .. data.payout
    local body = string.format(
        '{"runtimeUuid":"%s","steamId":"%s","sourceServerId":%.0f,"amount":%.0f,"reason":"npc.quest","idempotencyKey":"%s"}',
        data.character, data.steam, data.sourceServerId, data.credits, key)
    local requestId
    requestId = bridge.request(bridge.CHARACTER_CREDIT, body, function(result)
        if requestId and result.requestId == requestId and result.ok and result.idempotencyKey == key then
            local api = ApocBRHumanAPI
            if api and api.killQuestPaid then api.killQuestPaid(data.payout, result.transactionId) end
        end
    end)
end

Events.OnZombieCreate.Add(function(zombie)
    local api = ApocBRHumanAPI
    if api and api.killQuestZombieCreated then api.killQuestZombieCreated(zombie) end
end)

Events.OnZombieDead.Add(function(zombie)
    local api = ApocBRHumanAPI
    if api and api.killQuestZombieDied then api.killQuestZombieDied(zombie) end
end)

Events.OnTick.Add(function()
    local api, bridge = ApocBRHumanAPI, ApocBrApiBridge
    if not api or not api.killQuestPoll then return end
    local wallet = bridge and bridge.CHARACTER_CREDIT and bridge.isEnabled() or false
    for _ = 1, 8 do
        local data = api.killQuestPoll(wallet)
        if not data then return end
        if data.payout and wallet then
            requestCredit(bridge, data)
        elseif data.player then
            sendServerCommand(data.player, "ApocNpcKillQuest", "Status", {
                recipient = data.player:getOnlineID(), state = data.state, kills = data.kills, target = data.target,
            })
        end
    end
end)
