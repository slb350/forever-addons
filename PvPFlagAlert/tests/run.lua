-- Test runner for PvPFlagAlert.
-- Run from repo root: luajit PvPFlagAlert/tests/run.lua

dofile("PvPFlagAlert/tests/mock_wow.lua")

local function tocFiles()
  local files = {}
  local fh = assert(io.open("PvPFlagAlert/PvPFlagAlert.toc", "r"))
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
    local chunk = assert(loadfile("PvPFlagAlert/" .. file))
    chunk("PvPFlagAlert", ns)
  end
  mock.fireEvent("ADDON_LOADED", "PvPFlagAlert")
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

dofile("PvPFlagAlert/tests/test_pvpflag.lua")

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
