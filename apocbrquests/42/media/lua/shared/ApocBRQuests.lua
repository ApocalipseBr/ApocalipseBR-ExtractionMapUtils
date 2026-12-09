require "TM42_API"

if not (TM42 and TM42.API and TM42.API.isCompatible(4)) then
    print("ApocBR Quests: TheMission API v4 is required")
    return
end

local A = TM42.MissionAuthoring
local ok, reason = TM42.API.registerQuestPack("apocbrquests", {
    A.gather({
        id = "apocbrquests_engine_parts",
        letter = "M",
        category = "IGUI_ApocBRQuests_Category_Workshop",
        hidden = true,
        title = "IGUI_ApocBRQuests_EngineParts_Title",
        description = "IGUI_ApocBRQuests_EngineParts_Description",
        item = "Base.EngineParts",
        count = 10,
        exact = true,
        rewards = { A.rewardItem("Base.Wrench", 1) }
    })
})
if not ok then
    print("ApocBR Quests: quest pack registration failed: " .. tostring(reason))
end
