require "TM42_API"

if not (TM42 and TM42.API and TM42.API.isCompatible(8)) then
    print("ApocBR Quests: TheMission API v8 is required")
    return
end

local A = TM42.MissionAuthoring
local workshop = "IGUI_ApocBRQuests_Category_Workshop"
local enginePartsQuest = "apocbrquests_engine_parts"
local ok, reason = TM42.API.registerQuestPack("apocbrquests", {
    A.talk({
        id = "apocbrquests_meet_carlos",
        letter = "M",
        category = workshop,
        hidden = true,
        title = "IGUI_ApocBRQuests_MeetCarlos_Title",
        description = "IGUI_ApocBRQuests_MeetCarlos_Description",
        npcID = "carlos-oliveira",
        npcName = "Carlos Oliveira",
        sortOrder = 990
    }),
    A.gather({
        id = enginePartsQuest,
        letter = "M",
        category = workshop,
        hidden = true,
        title = "IGUI_ApocBRQuests_EngineParts_Title",
        description = "IGUI_ApocBRQuests_EngineParts_Description",
        item = "Base.EngineParts",
        count = 10,
        exact = true,
        consume = false,
        xpPerk = "Mechanics",
        xpAmount = 75,
        rewardRevision = 1,
        sortOrder = 1000
    }),
    A.talk({
        id = "apocbrquests_return_to_carlos",
        letter = "M",
        category = workshop,
        hidden = true,
        after = enginePartsQuest,
        discoverOnPrerequisite = true,
        title = "IGUI_ApocBRQuests_ReturnToCarlos_Title",
        description = "IGUI_ApocBRQuests_ReturnToCarlos_Description",
        npcID = "carlos-oliveira",
        npcName = "Carlos Oliveira",
        sortOrder = 1010,
        chooseItemReward = true,
        rewards = {
            A.rewardItem("ApocBRCarKeys.SpawnKey_SmallCar", 1),
            A.rewardItem("ApocBRCarKeys.SpawnKey_CarNormal", 1),
            A.rewardItem("ApocBRCarKeys.SpawnKey_PickUpTruck", 1),
            A.rewardItem("ApocBRCarKeys.SpawnKey_OffRoad", 1),
            A.rewardItem("ApocBRCarKeys.SpawnKey_SportsCar", 1),
        }
    })
})
if not ok then
    print("ApocBR Quests: quest pack registration failed: " .. tostring(reason))
end
