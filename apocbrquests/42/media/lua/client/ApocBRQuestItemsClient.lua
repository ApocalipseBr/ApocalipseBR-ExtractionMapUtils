if not isClient() then return end

require "TM42_API"
require "ISUI/ISInventoryPane"
local Items = require "ApocBRQuestItems"

local function readClue(player, item)
    if player:isDead() or item:getOutermostContainer() ~= player:getInventory() then return end
    sendClientCommand(player, "ApocBRQuestItems", "ReadClue", { itemID = item:getID() })
end

Events.OnFillInventoryObjectContextMenu.Add(function(playerIndex, context, selection)
    local player = getSpecificPlayer(playerIndex)
    if not player or player:isDead() then return end

    for _, item in ipairs(ISInventoryPane.getActualItems(selection)) do
        local rule = Items.find(item, "read")
        if rule and item:getOutermostContainer() == player:getInventory()
            and not Items.isDiscovered(player, rule.missionID) then
            context:addOption(getText("IGUI_ApocBRQuests_ReadClue"), player, readClue, item)
            return
        end
    end
end)
