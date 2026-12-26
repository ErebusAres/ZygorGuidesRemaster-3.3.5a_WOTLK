local root = (arg and arg[1]) or "."
local rows, now, reads = {}, 0, 0
local accepted, lost, completed = {}, {}, {}

GetTime = function() return now end
GetQuestLogTitle = function(index)
	reads = reads + 1
	local row = rows[index]
	if row then return row.title, 12, nil, nil, row.header, row.collapsed, nil, row.daily, row.id end
end
GetNumQuestLeaderBoards = function(index)
	if rows[index].count == "unavailable" then return end
	return rows[index].count
end
GetQuestLogLeaderBoard = function(index, questIndex)
	assert(rows[questIndex].count == 3)
	if index == 2 and not rows[questIndex].textReady then return nil, "monster", false end
	if index == 2 then return "Bears slain: 1/4", "monster", false end
	if index == 3 then return "Boars slain: 3/3", "monster", true end
	return "Wolves slain: 2/5", "monster", false
end
table.wipe = function(t)
	for key in pairs(t) do t[key] = nil end
end
ERR_QUEST_COMPLETE_S = "%s completed."
QUEST_MONSTERS_KILLED = "%s: %d/%d"
QUEST_ITEMS_NEEDED = QUEST_MONSTERS_KILLED
ZygorGuidesViewer = {
	startups = {},
	recentlyAcceptedQuests = {},
	Debug = function() end,
	NewQuestEvent = function(_, title, id) accepted[#accepted + 1] = {title, assert(id)} end,
	LostQuestEvent = function(_, title, id) lost[#lost + 1] = {title, assert(id)} end,
	CompletedQuestEvent = function(_, title, id, daily)
		completed[#completed + 1] = {title = title, id = id, daily = daily}
	end,
}
assert(loadfile(root.."/QuestTracking.lua"))()
local viewer = ZygorGuidesViewer
local initialized=0
function viewer:TryToCompleteStep() end
function viewer:OnFirstQuestLogUpdate() initialized=initialized+1 self.questLogInitialized=true end
ZygorRM={loaded={}}
viewer:QUEST_LOG_UPDATE_QuestTracking()
viewer:QuestTracking_SafetyPoll()
assert(reads==0, "disabled guides should not scan")
ZygorRM.loaded.Guides=true
for i=1,100 do viewer:QUEST_LOG_UPDATE_QuestTracking() end
assert(reads==50 and initialized==0,"one cold scan, even before guide readiness")
now=0.21
viewer.guidesloaded=true
for i=1,100 do viewer:QUEST_LOG_UPDATE_QuestTracking() end
assert(reads==100 and initialized==1,"one warm scan, one startup")
ZygorRM=nil
local function poll()
	now = now + 2
	viewer:QuestTracking_SafetyPoll()
end

rows = {
	{title = "ID not ready", header = true, collapsed = true},
	{title = "[12D+] Hunt", id = 101, count = 3},
	{title = "Count not ready", id = 102},
	{title = "Count unavailable", id = 103, count = "unavailable"},
	{title = "ID not ready", count = 0},
}
poll()
assert(#viewer.quests == 4 and #accepted == 3, "headers and missing IDs must not fire acceptance events")
local hunt = assert(viewer.questsbyid[101])
assert(hunt.title == "Hunt", "strip the level prefix without changing the quest name")
assert(hunt.goals[1].num == 2 and hunt.goals[1].needed == 5)
assert(#hunt.goals == 3 and not hunt.goals[2].item and not hunt.goals[2].complete)
assert(hunt.goals[3].item == "Boars slain" and hunt.goalsNamed["Boars slain"] == hunt.goals[3])
assert(not next(viewer.questsbyid[102].goals) and not next(viewer.questsbyid[103].goals))
assert(viewer.quests[4].title == "ID not ready", "retain an unindexed row in the visible snapshot")
viewer:CHAT_MSG_SYSTEM_QuestTracking("CHAT_MSG_SYSTEM", "ID not ready completed.")
assert(#completed == 1 and completed[1].title == "ID not ready" and completed[1].id == nil,
	"send completion to the title fallback when the matching row has no ID")

rows[5] = nil
rows[2].textReady = true
poll()
assert(#viewer.quests == 3 and #lost == 0, "disappearing unindexed rows must not fire loss events")
assert(viewer.questsbyid[101].goals[2].item == "Bears slain", "restore objective text in its original slot")

rows[4] = nil
viewer.recentlyAcceptedQuests[103] = true
viewer.recentlyAcceptedQuests["Count unavailable"] = true
poll()
assert(#lost == 1 and lost[1][2] == 103, "identified rows still fire normal loss events")
assert(not viewer.recentlyAcceptedQuests[103] and not viewer.recentlyAcceptedQuests["Count unavailable"])

rows[4] = {title = "ID not ready", count = 0}
poll()
rows[4].id = 104
rows[4].daily = true
poll()
assert(viewer.questsbyid[104] and #accepted == 4 and accepted[4][2] == 104, "accept once the ID becomes available")
viewer:CHAT_MSG_SYSTEM_QuestTracking("CHAT_MSG_SYSTEM", "ID not ready completed.")
assert(#completed == 2 and completed[2].id == 104 and completed[2].daily,
	"send the quest ID and daily flag when available")

print("PASS: quest tracking tolerates missing objective counts and IDs")
