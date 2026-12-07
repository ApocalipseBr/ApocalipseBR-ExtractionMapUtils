if not isClient() then return end

local labels = {
    available = "IGUI_ApocExtractionMapUtils_KillQuestAvailable",
    active = "IGUI_ApocExtractionMapUtils_KillQuestActive",
    ready = "IGUI_ApocExtractionMapUtils_KillQuestReady",
    pending = "IGUI_ApocExtractionMapUtils_KillQuestPending",
    paid = "IGUI_ApocExtractionMapUtils_KillQuestPaid",
    unavailable = "IGUI_ApocExtractionMapUtils_KillQuestUnavailable",
}

Events.OnServerCommand.Add(function(module, command, args)
    if module ~= "ApocNpcKillQuest" or command ~= "Status" or type(args) ~= "table" then return end
    local label = labels[args.state]
    if not label then return end
    for index = 0, getNumActivePlayers() - 1 do
        local player = getSpecificPlayer(index)
        if player and player:getOnlineID() == args.recipient then
            local text
            if args.state == "active" then text = getText(label, args.kills, args.target)
            elseif args.state == "available" then text = getText(label, args.target)
            else text = getText(label) end
            HaloTextHelper.addText(player, text)
            return
        end
    end
end)
