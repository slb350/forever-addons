test("summon keyword matching handles common requests and ignores chatter", function()
  local ns = freshAddon()
  truthy(ns.Data.IsSummonRequest("123"))
  truthy(ns.Data.IsSummonRequest("  123 please "))
  truthy(ns.Data.IsSummonRequest("can I get a summon?"))
  truthy(ns.Data.IsSummonRequest("sum pls"))
  falsy(ns.Data.IsSummonRequest("I have 1234 gold"))
  falsy(ns.Data.IsSummonRequest("let's assume boss is next"))
  falsy(ns.Data.IsSummonRequest(""))
end)

test("dormant on non-warlock characters", function()
  local ns = freshAddon(function()
    mock.playerClass = "DRUID"
  end)
  local state = ns.BuildState()
  falsy(state.visible)
  falsy(state.isWarlock)
end)

test("auto-queues out-of-zone party members and adds chat requests", function()
  local ns = freshAddon()
  local q = ns.GetQueue()
  eq(#q, 1, "Grom out of zone should be queued")
  eq(q[1].name, "Grom")
  eq(q[1].reason, "zone")

  mock.fireEvent("CHAT_MSG_PARTY", "123 pls", "Liz-Realm")
  q = ns.GetQueue()
  eq(#q, 2, "Liz should be added on 123")
  eq(q[2].name, "Liz")
  eq(q[2].reason, "chat")
  truthy(#mock.soundsPlayed >= 1, "sound plays on chat summon request")
end)

test("announces summon on cast start and removes member on cast finish", function()
  local ns = freshAddon()
  mock.fireEvent("CHAT_MSG_PARTY", "123", "Liz-Realm")
  mock.units.target = { name = "Liz-Realm", online = true }
  mock.fireEvent("UNIT_SPELLCAST_START", "player", "cast1", 698)
  eq(#mock.chatSent, 1, "summon announcement sent")
  eq(mock.chatSent[1].channel, "PARTY")
  truthy(mock.chatSent[1].msg:find("Liz"), "announcement names target")

  mock.fireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast1", 698)
  local q = ns.GetQueue()
  eq(#q, 1, "Liz removed from queue after summon")
  eq(q[1].name, "Grom")
end)

test("recognizes Forever rank-specific Healthstone and Soulstone items", function()
  local ns = freshAddon(function()
    mock.items = { [6265] = 2, [19011] = 1, [16895] = 1 } -- Greater HS (imp 2/2) + Greater SS
    mock.units.party1.auras = {
      { spellId = 20764, expirationTime = 1100 }, -- Greater Soulstone Resurrection (100s left)
    }
  end)
  local state = ns.BuildState()
  truthy(state.lowShards, "2 shards <= threshold 3")
  eq(state.healthstone.ownedItem.itemID, 19011)
  eq(state.healthstone.ownedItem.rank, "Greater")
  eq(state.soulstone.ownedItem.itemID, 16895)
  truthy(state.soulstone.activeBuff ~= nil, "detected Greater Soulstone Resurrection buff")
  eq(state.soulstone.activeBuff.holder, "Liz")
  truthy(state.ssExpiring, "100s <= 2m warn threshold")
end)

test("does not mutate secure buttons during combat lockdown", function()
  local ns = freshAddon()
  mock.inCombat = true
  -- Must not error when refreshing during combat
  ns.Refresh()
  mock.inCombat = false
  mock.fireEvent("PLAYER_REGEN_ENABLED")
  truthy(ns.Panel.GetFrame():IsShown())
end)

test("registers Settings options and supports /lu test", function()
  local ns = freshAddon(function()
    mock.playerClass = "DRUID"
  end)
  eq(#mock.registeredCategories, 1)
  SlashCmdList.LOCKUTILITY("test")
  truthy(ns.Panel.GetFrame():IsShown(), "test mode previews panel even on non-warlock")
  SlashCmdList.LOCKUTILITY("test")
  falsy(ns.Panel.GetFrame():IsShown(), "second test call hides preview")
end)
