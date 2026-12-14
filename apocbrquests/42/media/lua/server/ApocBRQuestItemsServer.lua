if not isServer() then return end

require "TM42_API"
local Items = require "ApocBRQuestItems"

local function onClientCommand(module, command, player, args)
    if module ~= "ApocBRQuestItems" or command ~= "ReadClue" then return end
    if not player or player:isDead() or type(args) ~= "table" then return end

    local itemID = args.itemID
    if type(itemID) ~= "number" or itemID < -2147483648 or itemID > 2147483647
        or itemID ~= math.floor(itemID) then return end

    local item = player:getInventory():getItemWithIDRecursiv(itemID)
    local rule = Items.find(item, "read")
    if rule and not Items.isDiscovered(player, rule.missionID) then
        TM42.API.unlockMission(player, rule.missionID)
    end
end

local nextPickupCheck = 0
local function checkPickups()
    local now = getTimestampMs()
    if now < nextPickupCheck then return end
    nextPickupCheck = now + 250

    -- Ordinary multiplayer transfers update the server inventory in Java.
    -- Check possession here to cover ground, container and nested-bag pickups.
    local players = getOnlinePlayers()
    for i = 0, players:size() - 1 do
        local player = players:get(i)
        if not player:isDead() then
            for _, rule in ipairs(Items) do
                if rule.trigger == "pickup" and not Items.isDiscovered(player, rule.missionID)
                    and player:getInventory():getFirstTypeRecurse(rule.itemType) then
                    TM42.API.unlockMission(player, rule.missionID)
                end
            end
        end
    end
end

local function onZombieDead(zombie)
    local killer = zombie:getAttackedBy()
    if not killer or not instanceof(killer, "IsoPlayer") then return end
    local onlineID = killer:getOnlineID()
    if onlineID < 0 or getPlayerByOnlineID(onlineID) ~= killer then return end

    local inventory = zombie:getInventory()
    if not inventory then return end
    local data = zombie:getModData()
    if data.ApocBRQuestLootRolled then return end
    data.ApocBRQuestLootRolled = true

    -- This inventory becomes corpse loot. Each kill rolls at most one clue.
    local roll = ZombRand(10000)
    for _, rule in ipairs(Items) do
        if roll < rule.dropChance then
            local mission = TM42.getMissionById(rule.missionID)
            if mission and TM42.isDiscoverySequence(mission.sequenceID) then
                inventory:AddItem(rule.itemType)
            end
            return
        end
        roll = roll - rule.dropChance
    end
end

Events.OnClientCommand.Add(onClientCommand)
Events.OnTick.Add(checkPickups)
Events.OnZombieDead.Add(onZombieDead)
