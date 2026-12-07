-- Test runner for LizQuest.
-- Run from repo root: luajit LizQuest/tests/run.lua

dofile("LizQuest/tests/mock_wow.lua")

local function tocFiles()
  local files = {}
  local fh = assert(io.open("LizQuest/LizQuest.toc", "r"))
  for line in fh:lines() do
    line = line:gsub("%s+$", "")
    if line ~= "" and line:sub(1, 2) ~= "##" then
      files[#files + 1] = line
    end
  end
  fh:close()
  return files
end

local addonFiles = tocFiles()

function _G.freshAddon(preSetup)
  mock.reset()
  if preSetup then
    preSetup()
  end
  local ns = {}
  for _, file in ipairs(addonFiles) do
    local chunk = assert(loadfile("LizQuest/" .. file))
    chunk("LizQuest", ns)
  end
  mock.fireEvent("ADDON_LOADED", "LizQuest")
  mock.flushTimers()
  return ns
end

local tests = {}

function _G.test(name, fn)
  tests[#tests + 1] = { name = name, fn = fn }
end

function _G.eq(actual, expected, label)
  if actual ~= expected then
    error(
      string.format("%s: expected [%s], got [%s]", label or "value", tostring(expected), tostring(actual)),
      2
    )
  end
end

function _G.truthy(value, label)
  if not value then
    error(string.format("%s: expected truthy, got [%s]", label or "value", tostring(value)), 2)
  end
end

function _G.falsy(value, label)
  if value then
    error(string.format("%s: expected falsy, got [%s]", label or "value", tostring(value)), 2)
  end
end

dofile("LizQuest/tests/test_lizquest.lua")
dofile("LizQuest/tests/test_modal_and_hider.lua")
dofile("LizQuest/tests/test_questlog_pin.lua")

local failures = 0
for _, t in ipairs(tests) do
  local ok, err = pcall(t.fn)
  if ok then
    print("PASS " .. t.name)
  else
    failures = failures + 1
    print("FAIL " .. t.name .. ": " .. tostring(err))
  end
end

print(string.format("%d tests, %d failures", #tests, failures))
os.exit(failures == 0 and 0 or 1)
