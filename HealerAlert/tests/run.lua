-- LuaJIT test runner for HealerAlert.
local realPrint = print
local info = debug.getinfo(1, "S")
local dir = info.source:match("^@(.*/)") or "./"
local addonDir = dir .. "../"

dofile(dir .. "mock_wow.lua")

local passed, failed = 0, 0

local function loadAddon()
  local ns = {}
  local files = { "Data.lua", "Inspect.lua", "TankTracker.lua", "Core.lua", "Display.lua", "Options.lua" }
  for _, f in ipairs(files) do
    local chunk, err = loadfile(addonDir .. f)
    if not chunk then
      error("Failed to load " .. f .. ": " .. tostring(err))
    end
    chunk("HealerAlert", ns)
  end
  return ns
end

function _G.freshAddon(setupFn)
  mock.reset()
  if setupFn then
    setupFn()
  end
  local ns = loadAddon()
  mock.fireEvent("ADDON_LOADED", "HealerAlert")
  mock.fireEvent("PLAYER_ENTERING_WORLD", true, false)
  return ns
end

function _G.eq(actual, expected, msg)
  if actual ~= expected then
    error(string.format("%s: expected %s, got %s", msg or "assert eq", tostring(expected), tostring(actual)), 2)
  end
end

function _G.truthy(v, msg)
  if not v then
    error(string.format("%s: expected truthy, got %s", msg or "assert truthy", tostring(v)), 2)
  end
end

function _G.falsy(v, msg)
  if v then
    error(string.format("%s: expected falsy, got %s", msg or "assert falsy", tostring(v)), 2)
  end
end

function _G.test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    passed = passed + 1
    realPrint("PASS " .. name)
  else
    failed = failed + 1
    realPrint("FAIL " .. name .. "\n  " .. tostring(err))
  end
end

dofile(dir .. "test_healeralert.lua")

realPrint(string.format("%d tests, %d failures", passed + failed, failed))
if failed > 0 then
  os.exit(1)
end
