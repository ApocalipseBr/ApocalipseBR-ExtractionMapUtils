if not isServer() then return end
require "ApocExtractionMapUtils_HumanDialogs"
local D = ApocExtractionMapUtils.HumanDialogs
D.actions = D.actions or {}

-- Installed server code owns actions. Database/client payloads never contain code.
function D.registerAction(id, callback)
    assert(type(id) == "string" and #id <= 100 and id:match("^[%w_.-]+$"), "Invalid action id")
    assert(type(callback) == "function" and not D.actions[id], "Invalid or duplicate action handler")
    D.actions[id] = callback
end

function D.executeAction(player, context, action)
    local fallback = { success = false, responsePool = action.responsePrefix .. ".unavailable", close = false }
    local handler = D.actions[action.id]
    local missionID = action.id:match("^themission%.unlock%.([%w_.-]+)$")
    if missionID then
        local api = TM42 and TM42.API
        if not api or type(api.unlockMission) ~= "function" then return fallback end
        local ok, unlocked, reason = pcall(api.unlockMission, player, missionID)
        if not ok or unlocked ~= true then
            D.log("server", "mission_unlock_failed", { missionID = missionID, reason = ok and reason or unlocked })
            return fallback
        end
        return { success = true, responsePool = action.responsePrefix .. ".success" }
    end
    if not handler then return fallback end
    local ok, result = pcall(handler, { player = player, npcKey = context.key, npcId = context.id,
        token = context.token, option = context.option, sequence = context.sequence, responsePrefix = action.responsePrefix })
    if not ok or type(result) ~= "table" or type(result.responsePool) ~= "string" then
        D.log("server", "action_failed", { action = action.id })
        return fallback
    end
    return result
end
return D
