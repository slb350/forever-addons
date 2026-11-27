-- Unit tests for LizQuest combat-safe Quest Info modal and Blizzard tracker hiding.

local function seedModalQuestLog()
  mock.questLog = {
    { isHeader = true, title = "Westfall" },
    { isHeader = false, questLogIndex = 2, questID = 22, title = "Goretusk Liver Pie", level = 12 },
    { isHeader = false, questLogIndex = 3, questID = 102, title = "Patrolling Westfall", level = 13 },
  }
  for _, q in ipairs(mock.questLog) do
    if not q.isHeader then
      mock.onQuest[q.questID] = true
      mock.titles[q.questID] = q.title
    end
  end
  mock.objectives[22] = {
    { text = "Goretusk Liver: 5/8", finished = false },
    { text = "Salma Saldean's Spice: 1/1", finished = true },
  }
  mock.questTexts[22] = {
    description = "Bring 8 Goretusk Livers to Salma Saldean at Saldean's Farm in Westfall.",
    objectiveSummary = "Collect 8 Goretusk Livers for Salma Saldean.",
  }
  mock.questTags[22] = { tagName = "Group", isElite = true }
  mock.suggestedGroup[22] = 3
  mock.rewardXP[22] = 975
  mock.rewardMoney[22] = 1250
  mock.rewardItems[22] = {
    { name = "Goretusk Liver Pie", texture = 134001, count = 5, quality = 1, itemID = 724 },
  }
  mock.choiceItems[22] = {
    { name = "Farmhand Gloves", texture = 132950, count = 1, quality = 2, itemID = 1410 },
  }
  mock.completed[102] = true
  mock.completionTexts[102] = "Report back to Captain Danuvin at Sentinel Hill."
end

local function findRow(questID)
  for _, f in ipairs(mock.frames) do
    if f.questData and f.questData.questID == questID and f:IsShown() then
      return f
    end
  end
  return nil
end

test("quest info modal opens safely during combat with full details, rewards, and live updates", function()
  local ns = freshAddon(seedModalQuestLog)
  mock.selectedQuestID = 102

  -- Enter combat before clicking the quest row
  mock.inCombat = true
  mock.fireEvent("PLAYER_REGEN_DISABLED")

  local row22 = findRow(22)
  truthy(row22, "found quest 22 row")

  -- Left-clicking during combat opens the modal without calling Blizzard Quest Log
  row22.scripts.OnClick(row22, "LeftButton")
  local modal = mock.namedFrames["LizQuestDetailFrame"]
  truthy(modal and modal:IsShown(), "quest info modal shown during combat")
  eq(ns.QuestModal.GetCurrentQuestID(), 22, "modal displays quest 22")
  eq(#mock.openedQuestLogIDs, 0, "Blizzard Quest Log not touched during combat")
  eq(mock.selectedQuestID, 102, "prior quest selection restored after reading text")

  local d = modal.currentDetails
  eq(d.title, "Goretusk Liver Pie", "modal title")
  eq(d.level, 12, "modal level")
  eq(d.headerTitle, "Westfall", "modal zone header")
  eq(d.tagName, "Group", "modal tag")
  eq(d.suggestedGroup, 3, "modal suggested group")
  eq(d.description, "Bring 8 Goretusk Livers to Salma Saldean at Saldean's Farm in Westfall.", "modal description")
  eq(d.objectiveSummary, "Collect 8 Goretusk Livers for Salma Saldean.", "modal objective summary")
  eq(#d.objectives, 2, "modal objectives count")
  eq(d.xp, 975, "modal XP reward")
  eq(d.money, 1250, "modal money reward")
  eq(#d.rewards, 1, "modal fixed reward count")
  eq(#d.choices, 1, "modal choice reward count")
  eq(modal.logBtn.labelFS:GetText(), ns.L.MODAL_BTN_LOG_COMBAT, "log button reflects combat state")

  -- Clicking Quest Log footer button in combat does not call protected QuestMapFrame_OpenToQuestDetails
  modal.logBtn.scripts.OnClick(modal.logBtn, "LeftButton")
  eq(#mock.openedQuestLogIDs, 0, "Quest Log button blocked safely in combat")

  -- OpenQuestInLog fallback during combat also opens modal safely instead of throwing
  ns.Actions.OpenQuestInLog(102)
  eq(ns.QuestModal.GetCurrentQuestID(), 102, "OpenQuestInLog falls back to modal in combat")
  eq(modal.currentDetails.completionText, "Report back to Captain Danuvin at Sentinel Hill.", "shows completion text")

  -- Pinning from modal works during combat
  modal.pinBtn.scripts.OnClick(modal.pinBtn, "LeftButton")
  truthy(ns.db.pinnedQuests[102], "pin button toggles pin during combat")
  eq(modal.pinBtn.labelFS:GetText(), ns.L.MODAL_BTN_UNPIN, "pin button label updates to Unpin")

  -- Live objective progress updates an open modal during combat
  row22.scripts.OnClick(row22, "LeftButton")
  mock.objectives[22][1].text = "Goretusk Liver: 6/8"
  ns.RefreshNow()
  eq(modal.currentDetails.objectives[1].text, "Goretusk Liver: 6/8", "open modal refreshes live progress")

  -- Turning in the displayed quest closes the modal automatically
  mock.onQuest[22] = false
  mock.fireEvent("QUEST_TURNED_IN", 22)
  falsy(modal:IsShown(), "modal closes when displayed quest is turned in")

  -- Leaving combat re-enables Blizzard Quest Log button
  row22 = findRow(102)
  row22.scripts.OnClick(row22, "LeftButton")
  mock.inCombat = false
  mock.fireEvent("PLAYER_REGEN_ENABLED")
  eq(modal.logBtn.labelFS:GetText(), ns.L.MODAL_BTN_LOG, "log button restored out of combat")
  modal.logBtn.scripts.OnClick(modal.logBtn, "LeftButton")
  eq(mock.openedQuestLogIDs[1], 102, "Quest Log button opens Blizzard log out of combat")

  -- Close button hides modal
  modal.closeBtn.scripts.OnClick(modal.closeBtn, "LeftButton")
  falsy(modal:IsShown(), "close button hides modal")
end)

test("Blizzard ObjectiveTrackerFrame stays invisible via hidden parent even on DirtiableMixin closure, EditMode reparent, and combat", function()
  local ns = freshAddon(seedModalQuestLog)
  local hider = mock.namedFrames["LizQuestBlizzardHider"]

  truthy(hider, "hidden parent frame created")
  falsy(hider:IsShown(), "hidden parent frame is hidden")
  eq(_G.ObjectiveTrackerFrame:GetParent(), hider, "ObjectiveTrackerFrame reparented to hidden parent")
  falsy(_G.ObjectiveTrackerFrame:IsVisible(), "ObjectiveTrackerFrame is not visible")

  -- Even when DirtiableMixin calls its pre-bound unhooked Update closure, tracker stays hidden
  _G.ObjectiveTrackerFrame._dirtyUpdateClosure()
  falsy(_G.ObjectiveTrackerFrame:IsShown(), "DirtiableMixin closure cannot show tracker")
  falsy(_G.ObjectiveTrackerFrame:IsVisible(), "DirtiableMixin closure cannot make tracker visible")

  -- Even when EditMode / RightManagedFrameContainer calls SetParent back to UIParent, hook immediately restores hidden parent
  _G.ObjectiveTrackerFrame:SetParent(_G.UIParentRightManagedFrameContainer)
  eq(_G.ObjectiveTrackerFrame:GetParent(), hider, "SetParent hook keeps tracker in hidden parent")
  falsy(_G.ObjectiveTrackerFrame:IsVisible(), "tracker remains invisible after EditMode SetParent")

  -- During combat, even if Blizzard calls raw Show() directly, hidden parent guarantees IsVisible() == false
  mock.inCombat = true
  _G.ObjectiveTrackerFrame.shown = true
  falsy(_G.ObjectiveTrackerFrame:IsVisible(), "hidden parent keeps tracker invisible even during combat")

  -- Disabling replaceDefault restores original managed parent and visibility
  mock.inCombat = false
  ns.db.replaceDefault = false
  ns.Tracker.ApplyBlizzardTrackerState()
  eq(_G.ObjectiveTrackerFrame:GetParent(), _G.UIParentRightManagedFrameContainer, "restores original managed parent")
  truthy(_G.ObjectiveTrackerFrame:IsVisible(), "Blizzard tracker visible again when replaceDefault is off")
end)
