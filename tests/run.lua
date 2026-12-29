-- Unit tests for throughline.lua. From the repository root:
--
--   luajit tests/run.lua        (or lua5.4 tests/run.lua)
--   luajit tests/run.lua dates  only the files whose name contains "dates"
--
-- Exits 0 when every test passes, 1 otherwise.

local dir = string.match(arg[0], "^(.*)[/\\]") or "."
package.path = dir .. "/?.lua;" .. package.path

local fake = require("fake_sb")
fake.install()
local chunk = assert(loadfile(dir .. "/../throughline.lua"))
chunk()
local tl = assert(throughline, "throughline.lua did not set the global throughline")
assert(tl._test, "throughline.lua has no tl._test table")

local files = {
  "dates_test", "text_test", "frontmatter_test", "task_line_test",
  "set_task_attr_test", "blocks_test", "focus_test", "settings_test",
  "delete_projection_test", "overview_test", "capture_test",
  "state_write_test", "reorder_test", "owner_answers_test",
  "board_test", "pending_test", "odd_values_test", "progress_test",
  "ai_test", "keys_test", "completed_test", "repeat_test", "find_test",
  "patch_test",
}

local passed, failed = 0, 0

local function show(v)
  if type(v) == "string" then return (string.gsub(string.format("%q", v), "\\\n", "\\n")) end
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = tostring(k) .. "=" .. show(v[k]) end
  return "{" .. table.concat(parts, ", ") .. "}"
end

local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

-- what each test file gets: test(name, fn) and eq(got, want)
local t = {
  tl = tl, fn = tl._test, fake = fake, show = show,
}
function t.eq(got, want, what)
  if not same(got, want) then
    error((what and (what .. ": ") or "") .. "\n    want " .. show(want) .. "\n    got  " .. show(got), 2)
  end
end
local current
function t.test(name, fn)
  fake.reset()
  local ok, err = pcall(fn)
  if ok then
    passed = passed + 1
  else
    failed = failed + 1
    print("FAIL " .. current .. ": " .. name .. "\n    " .. tostring(err))
  end
end

local only = arg[1]
for _, f in ipairs(files) do
  if not only or string.find(f, only, 1, true) then
    current = f
    local run = assert(loadfile(dir .. "/" .. f .. ".lua"))()
    run(t)
  end
end

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
