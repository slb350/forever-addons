local _, ns = ...

local QuestLogHook = {}

local PIN_ATLAS_ACTIVE = "Waypoint-MapPin-Tracked"
local PIN_ATLAS_INACTIVE = "Waypoint-MapPin-Untracked"

local menuHooksRegistered = false
local listHookRegistered = false
local detailsHooksRegistered = false
local popupHookRegistered = false

local rowPinButtons = setmetatable({}, { __mode = "k" })
local detailsPinBtn = nil
local popupPinBtn = nil

local function isQuestPinned(questID)
  return type(questID) == "number"
    and ns.db ~= nil
    and ns.db.pinnedQuests ~= nil
    and ns.db.pinnedQuests[questID] == true
end

local function isValidLogQuest(questID)
  if type(questID) ~= "number" or questID <= 0 then
    return false
  end
  if C_QuestLog and C_QuestLog.IsOnQuest then
    return C_QuestLog.IsOnQuest(questID) == true
  end
  return true
end

local function playToggleSound(willBePinned)
  if not (PlaySound and SOUNDKIT) then
    return
  end
  local kit = willBePinned and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF
  if kit then
    pcall(PlaySound, kit)
  end
end

local function showPinTooltip(owner, pinned)
  if not GameTooltip then
    return
  end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(ns.L.ADDON_NAME, 1.0, 0.82, 0.35)
  if GameTooltip.AddLine then
    local line = pinned and ns.L.TIP_QUESTLOG_UNPIN or ns.L.TIP_QUESTLOG_PIN
    GameTooltip:AddLine(line, 0.95, 0.96, 0.97, true)
  end
  GameTooltip:Show()
end

local function hidePinTooltip()
  if GameTooltip then
    GameTooltip:Hide()
  end
end

local function applyRowPinVisual(btn, pinned)
  btn.isPinned = pinned
  if btn.icon then
    if btn.icon.SetAtlas then
      btn.icon:SetAtlas(pinned and PIN_ATLAS_ACTIVE or PIN_ATLAS_INACTIVE)
    end
    if btn.icon.SetDesaturated then
      btn.icon:SetDesaturated(not pinned)
    end
    if btn.icon.SetAlpha then
      btn.icon:SetAlpha(pinned and 1.0 or (btn.isHovered and 0.95 or 0.42))
    end
  elseif btn.fallbackFS then
    btn.fallbackFS:SetText("*")
    if pinned then
      btn.fallbackFS:SetTextColor(1.0, 0.82, 0.25, 1.0)
    else
      btn.fallbackFS:SetTextColor(0.65, 0.68, 0.72, btn.isHovered and 0.95 or 0.45)
    end
  end
end

local function getOrCreateRowPinButton(titleFrame)
  local btn = rowPinButtons[titleFrame]
  if btn then
    return btn
  end

  btn = CreateFrame("Button", nil, titleFrame)
  btn:SetSize(16, 16)
  btn:RegisterForClicks("LeftButtonUp")

  local baseLevel = (titleFrame.Checkbox and titleFrame.Checkbox.GetFrameLevel and titleFrame.Checkbox:GetFrameLevel())
    or (titleFrame.GetFrameLevel and titleFrame:GetFrameLevel())
    or 1
  if btn.SetFrameLevel then
    btn:SetFrameLevel(baseLevel + 2)
  end

  local icon = btn:CreateTexture(nil, "ARTWORK")
  icon:SetSize(14, 14)
  icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
  if icon.SetAtlas then
    btn.icon = icon
  else
    icon:Hide()
    local fs = btn:CreateFontString(nil, "OVERLAY")
    fs:SetPoint("CENTER", btn, "CENTER", 0, 0)
    fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
    btn.fallbackFS = fs
  end

  local hl = btn:CreateTexture(nil, "HIGHLIGHT")
  hl:SetSize(14, 14)
  hl:SetPoint("CENTER", btn, "CENTER", 0, 0)
  if hl.SetAtlas then
    hl:SetAtlas(PIN_ATLAS_ACTIVE)
  else
    hl:SetColorTexture(1.0, 0.82, 0.35, 0.35)
  end
  if hl.SetBlendMode then
    hl:SetBlendMode("ADD")
  end
  if hl.SetAlpha then
    hl:SetAlpha(0.35)
  end
  btn.highlight = hl

  btn:SetScript("OnEnter", function(self)
    self.isHovered = true
    applyRowPinVisual(self, isQuestPinned(self.questID))
    showPinTooltip(self, isQuestPinned(self.questID))
  end)
  btn:SetScript("OnLeave", function(self)
    self.isHovered = false
    applyRowPinVisual(self, isQuestPinned(self.questID))
    hidePinTooltip()
  end)
  btn:SetScript("OnClick", function(self)
    local qid = self.questID
    if not isValidLogQuest(qid) then
      return
    end
    playToggleSound(not isQuestPinned(qid))
    if ns.TogglePinQuest then
      ns.TogglePinQuest(qid)
    end
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(self) then
      showPinTooltip(self, isQuestPinned(qid))
    end
  end)

  rowPinButtons[titleFrame] = btn
  return btn
end

local function updateRowPinButtons()
  if not (QuestScrollFrame and QuestScrollFrame.titleFramePool and QuestScrollFrame.titleFramePool.EnumerateActive) then
    return
  end

  local layoutDirty = false
  for titleFrame in QuestScrollFrame.titleFramePool:EnumerateActive() do
    local qid = titleFrame and titleFrame.questID
    if type(qid) == "number" and qid > 0 then
      local btn = getOrCreateRowPinButton(titleFrame)
      btn.questID = qid

      local anchorRight = titleFrame.Checkbox
      if titleFrame.StorylineTexture and titleFrame.StorylineTexture:IsShown() then
        anchorRight = titleFrame.StorylineTexture
      elseif titleFrame.TagTexture and titleFrame.TagTexture:IsShown() then
        anchorRight = titleFrame.TagTexture
      end

      btn:ClearAllPoints()
      if anchorRight then
        btn:SetPoint("RIGHT", anchorRight, "LEFT", -3, 0)
      else
        btn:SetPoint("TOPRIGHT", titleFrame, "TOPRIGHT", -18, -7)
      end

      local oldTextH = titleFrame.Text and titleFrame.Text.GetHeight and titleFrame.Text:GetHeight() or nil
      if titleFrame.TagText and titleFrame.TagText:IsShown() then
        titleFrame.TagText:SetPoint("RIGHT", btn, "LEFT", -3, 0)
      elseif titleFrame.Text then
        titleFrame.Text:SetPoint("RIGHT", btn, "LEFT", -4, 0)
      end
      local newTextH = titleFrame.Text and titleFrame.Text.GetHeight and titleFrame.Text:GetHeight() or nil
      if oldTextH and newTextH and newTextH > (oldTextH + 0.5) and titleFrame.GetHeight and titleFrame.SetHeight then
        titleFrame:SetHeight(titleFrame:GetHeight() + (newTextH - oldTextH))
        layoutDirty = true
      end

      applyRowPinVisual(btn, isQuestPinned(qid))
      btn:Show()
    else
      local existing = rowPinButtons[titleFrame]
      if existing then
        existing.questID = nil
        existing:Hide()
      end
    end
  end

  if layoutDirty and QuestScrollFrame.Contents and QuestScrollFrame.Contents.Layout then
    QuestScrollFrame.Contents:Layout()
  end
end

local function makeDetailsPinButton(name, parent, width, getQuestID)
  local btn = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
  btn:SetSize(width, 22)
  btn:SetText(ns.L.QUESTLOG_BTN_PIN)
  btn:Hide()

  btn:SetScript("OnClick", function(self)
    local qid = getQuestID()
    if not isValidLogQuest(qid) then
      return
    end
    playToggleSound(not isQuestPinned(qid))
    if ns.TogglePinQuest then
      ns.TogglePinQuest(qid)
    end
    if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(self) then
      showPinTooltip(self, isQuestPinned(qid))
    end
  end)
  btn:SetScript("OnEnter", function(self)
    local qid = getQuestID()
    if isValidLogQuest(qid) then
      showPinTooltip(self, isQuestPinned(qid))
    end
  end)
  btn:SetScript("OnLeave", hidePinTooltip)

  return btn
end

local function getDetailsQuestID()
  if QuestMapFrame and QuestMapFrame.DetailsFrame and type(QuestMapFrame.DetailsFrame.questID) == "number" then
    return QuestMapFrame.DetailsFrame.questID
  end
  if C_QuestLog and C_QuestLog.GetSelectedQuest then
    local qid = C_QuestLog.GetSelectedQuest()
    if type(qid) == "number" and qid > 0 then
      return qid
    end
  end
  return nil
end

local function updateDetailsPinButton()
  local detailsFrame = QuestMapFrame and QuestMapFrame.DetailsFrame
  local backFrame = detailsFrame and detailsFrame.BackFrame
  if not backFrame then
    return
  end

  if not detailsPinBtn then
    detailsPinBtn = makeDetailsPinButton("LizQuestLogDetailsPinButton", backFrame, 98, getDetailsQuestID)
  end

  local qid = getDetailsQuestID()
  if not isValidLogQuest(qid) then
    detailsPinBtn:Hide()
    return
  end

  detailsPinBtn:ClearAllPoints()
  if backFrame.AccountCompletedNotice and backFrame.AccountCompletedNotice:IsShown() and backFrame.BackButton then
    detailsPinBtn:SetPoint("LEFT", backFrame.BackButton, "RIGHT", 8, 0)
  else
    detailsPinBtn:SetPoint("RIGHT", backFrame, "RIGHT", -11, 4)
  end

  local pinned = isQuestPinned(qid)
  detailsPinBtn:SetText(pinned and ns.L.QUESTLOG_BTN_UNPIN or ns.L.QUESTLOG_BTN_PIN)
  detailsPinBtn:Show()
end

local function getPopupQuestID()
  if QuestLogPopupDetailFrame and type(QuestLogPopupDetailFrame.questID) == "number" then
    return QuestLogPopupDetailFrame.questID
  end
  return nil
end

local function updatePopupPinButton()
  if not QuestLogPopupDetailFrame then
    return
  end

  if not popupPinBtn then
    popupPinBtn = makeDetailsPinButton("LizQuestPopupDetailsPinButton", QuestLogPopupDetailFrame, 88, getPopupQuestID)
  end

  local qid = getPopupQuestID()
  local showMapBtn = QuestLogPopupDetailFrame.ShowMapButton
  local hiddenForGamepad = showMapBtn ~= nil and showMapBtn.IsShown ~= nil and not showMapBtn:IsShown()
  if not isValidLogQuest(qid) or hiddenForGamepad then
    popupPinBtn:Hide()
    return
  end

  popupPinBtn:ClearAllPoints()
  if showMapBtn then
    popupPinBtn:SetPoint("RIGHT", showMapBtn, "LEFT", -6, 0)
  else
    popupPinBtn:SetPoint("TOPRIGHT", QuestLogPopupDetailFrame, "TOPRIGHT", -32, -30)
  end

  local pinned = isQuestPinned(qid)
  popupPinBtn:SetText(pinned and ns.L.QUESTLOG_BTN_UNPIN or ns.L.QUESTLOG_BTN_PIN)
  popupPinBtn:Show()
end

local function modifyQuestContextMenu(ownerRegion, rootDescription)
  local qid = ownerRegion and ownerRegion.questID
  if not isValidLogQuest(qid) then
    return
  end
  if not rootDescription or not rootDescription.CreateButton then
    return
  end
  if rootDescription.CreateDivider then
    rootDescription:CreateDivider()
  end
  local pinned = isQuestPinned(qid)
  local label = pinned and ns.L.QUESTLOG_MENU_UNPIN or ns.L.QUESTLOG_MENU_PIN
  rootDescription:CreateButton(label, function()
    playToggleSound(not isQuestPinned(qid))
    if ns.TogglePinQuest then
      ns.TogglePinQuest(qid)
    end
  end)
end

function QuestLogHook.Refresh()
  updateRowPinButtons()
  updateDetailsPinButton()
  updatePopupPinButton()
end

function QuestLogHook.Init()
  if not menuHooksRegistered and Menu and Menu.ModifyMenu then
    menuHooksRegistered = true
    Menu.ModifyMenu("MENU_QUEST_MAP_LOG_TITLE", modifyQuestContextMenu)
    Menu.ModifyMenu("MENU_QUEST_LOG_POPUP_DETAIL_FRAME", modifyQuestContextMenu)
  end

  if not listHookRegistered and hooksecurefunc and type(QuestLogQuests_Update) == "function" then
    listHookRegistered = true
    hooksecurefunc("QuestLogQuests_Update", updateRowPinButtons)
  end

  if not detailsHooksRegistered and hooksecurefunc then
    local hookedAny = false
    if type(QuestMapFrame_ShowQuestDetails) == "function" then
      hooksecurefunc("QuestMapFrame_ShowQuestDetails", updateDetailsPinButton)
      hookedAny = true
    end
    if type(QuestMapFrame_UpdateQuestDetailsButtons) == "function" then
      hooksecurefunc("QuestMapFrame_UpdateQuestDetailsButtons", function()
        updateDetailsPinButton()
        updatePopupPinButton()
      end)
      hookedAny = true
    end
    if hookedAny then
      detailsHooksRegistered = true
    end
  end

  if not popupHookRegistered and hooksecurefunc and QuestLogPopupDetailFrame and type(QuestLogPopupDetailFrame.ShowQuest) == "function" then
    popupHookRegistered = true
    hooksecurefunc(QuestLogPopupDetailFrame, "ShowQuest", updatePopupPinButton)
  end

  QuestLogHook.Refresh()
end

function QuestLogHook.GetRowPinButton(titleFrame)
  return rowPinButtons[titleFrame]
end

ns.QuestLogHook = QuestLogHook
