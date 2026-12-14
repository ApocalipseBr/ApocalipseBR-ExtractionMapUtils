local Items = {
    {
        itemType = "ApocBRQuests.WorkshopNote",
        missionID = "apocbrquests_meet_carlos",
        trigger = "read",
        dropChance = 50,
    },
    {
        itemType = "ApocBRQuests.WorkshopTag",
        missionID = "apocbrquests_meet_carlos",
        trigger = "pickup",
        dropChance = 50,
    },
}

function Items.find(item, trigger)
    if not item then return nil end
    local itemType = item:getFullType()
    for _, rule in ipairs(Items) do
        if rule.trigger == trigger and rule.itemType == itemType then return rule end
    end
end

function Items.isDiscovered(player, missionID)
    local discoveries = TM42.getModData(player)[TM42.Keys.discoveries]
    return discoveries and discoveries.missions and discoveries.missions[missionID] == true
end

return Items
