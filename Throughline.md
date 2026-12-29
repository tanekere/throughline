---
name: Library/tanekere/Throughline
description: "Read before changing the Throughline library itself: this page is its source code. To work with tasks and projects, load Throughline-Skill instead."
tags: meta/library
files:
- Throughline-Skill.md
share.uri: "ghr:tanekere/throughline/Throughline.md"
share.mode: pull
---
# Throughline

Tasks, projects and the notes you take while working, in one place. Full
documentation: https://github.com/tanekere/throughline

* A **task** is an ordinary markdown task. One that needs room for notes gets
  its own **task page** in `Tasks/`; the first task on that page is the task.
* Anywhere else, a task appears as a **projection**: a plain link,
  `- [[Tasks/rerun-load-test|rerun the load test]]`, drawn with the task's live
  state and due date. Click the icon or the date to edit the task (state,
  dates, blocked by, progress), the text to open the page.
* A **project** is a page tagged `#project` with a `status:` in its
  frontmatter. `${throughline.board()}` on it shows a board of its tasks.
* `${throughline.projects()}` shows every project as a card, grouped by status.
* `${throughline.focus()}` lists what needs doing: Overdue, Doing, Today, On
  hold, Upcoming, then Later and Backlog.

Commands start with `Throughline:`. Settings are under Throughline in
Configuration: Open.

Version 0.3.0-beta1. Throughline: About shows the version you have loaded.

## How it fits together

1. **Overview.** One page, usually your index, holds the projects overview and
   the Focus list: every project as a card, and every open task in the order
   to work through it.
2. **Projects.** Each project is a page tagged `#project`, with its board, its
   task list under `## Tasks`, and dated updates under `## Updates`.
3. **Tasks.** Each task that needs room has a task page in `Tasks/`. Its first
   task line is the task; the rest of the page is notes and subtasks.

On the levels above it, a task appears as a link with its live state. Change
it anywhere and its task page is what changes.

## Quick tutorial

About five minutes, on any space.

1. **Make a main page.** Open your index page and add these two lines:

   ```markdown
   ${throughline.projects()}

   ${throughline.focus()}
   ```

   That is your main board: the projects overview above, the Focus list below.
   Everything else is reachable from it. `/throughline-overview` inserts the
   two lines for you.

2. **Create a project.** Press **New project** in the overview's toolbar and
   give it a name, say "Website". Throughline creates `Projects/Website` with
   a board and opens it. To look around first, press **Create demo project**
   in the empty overview instead.

3. **Create tasks.** The preferred way is `/task`: under the project's
   `## Tasks` heading, type `/task` on an empty line and press Enter. Type what
   needs doing and press Enter. Each one gets a task page and a card. Add a few. With
   the mouse, **New task** at the bottom of the board's To do column does the
   same. From any other page, **Throughline: New task** (`Ctrl+.` then `n`,
   or the pen button in the top bar) asks for the task and its project.

4. **Set dates, a blocker and progress.** Under the board, the project's task
   list shows each task as a link. Click a task's icon to open its panel: pick
   a state, set a due date with the calendar, choose the task it is blocked
   by, or drag Progress. Open a card on the board for the same state buttons and fields. From
   the keyboard, type `/due`, `/scheduled`, `/blocked` or `/progress` on the
   task's line instead.

5. **Move work along.** Drag a card to Doing when you start it, and to Done
   when it is finished. Drag cards up and down to set their order.

6. **Say how the project is going.** In the overview, click the project's card
   (not its name) to open it, press **Post update**, pick On track, At risk or
   Off track, and write a line. The card shows that health from then on.

7. **Work from the Focus list.** Back on the main page, Focus lists what is
   overdue, what you are doing, what is due today and what is coming up. Click
   a row's icon to change its state, or its text to open it.

Tasks you write anywhere else, in a journal for example, show up in Focus too.
To give one a page and a card, put the cursor on it and type `/task`.
For the keyboard and vim, see KEYBOARD.md in the
[repository](https://github.com/tanekere/throughline/blob/main/KEYBOARD.md).

```space-lua
-- priority: 10
--[==[ 
-- How this file is laid out
--
--   Configuration     settings shown in Configuration: Open
--   Helpers           strings, dates, durations, pickers
--   States            what each task state means (its category) and where it
--                     goes on a board
--   Pages             reading and writing pages safely while one is open
--   Task pages        finding each task page's task; changing its state and
--                     its attributes
--   Task details      progress, blocked by, and the form that edits them
--   Board             ${throughline.board()}: columns, cards, drag and drop
--   Projects          status, dated updates, health, ${throughline.projects()}
--                     and the project commands
--   Focus             ${throughline.focus()}: sections, rows, the filter bar
--   Projections       live state and due date on links to task pages, and
--                     the panel for editing a task from its link
--   Background tick   work that runs once a second
--   Task commands     make, promote and delete task pages; /task
--
-- Three facts shape most of the code:
--
-- * Widgets are plain HTML. SilverBullet rebuilds one whenever data it read
--   changes, about half a second after a write, Throughline's own included.
--   When the user acts in one (drops a card, changes a status), the code
--   updates the HTML in place at once and writes the page. What the user
--   opened is kept in tl.openUI, so a rebuild draws it the same way
--   (SilverBullet does this itself for the sections of a Focus list).
--   Changes made elsewhere reach a widget the same way, through that rebuild.
-- * The index is the source for reading, but positions and fields in it can
--   lag behind the text. Every write therefore re-reads the page and checks
--   that the line it is about to change is the one it expects (for task
--   states, SilverBullet's object.update makes that check), and states
--   Throughline just wrote are remembered until the index shows them.
-- * In Space Lua, `date = f()` with no value from f leaves the local `date` as if
--   it were not declared: the name then reads an outer local or a global, here the
--   table `date`. The same for each name that gets no value in `a, date = f()`.
--   `local date = f()`, a parameter and `date = nil` do give nil.
--
-- Everything public hangs off the global `throughline` table (`tl` here), so
-- that widget directives and event handlers can reach it. ]==]

throughline = throughline or {}
local tl = throughline

-- The release this file belongs to. A release tag vX.Y.Z must match it (see
-- scripts/check-version.py), and so must the "Version" line above the code.
tl.version = "0.3.0-beta1"

--[==[ -------------------------------------------------------------------------
-- Configuration
--------------------------------------------------------------------------- ]==]

config.defineCategory {
  name = "Throughline",
  description = "Tasks, projects and task pages. Version " .. tl.version .. ".",
}

local changelogUrl = "https://github.com/tanekere/throughline/blob/main/CHANGELOG.md"

function tl.about()
  if editor.confirm("Throughline " .. tl.version .. ". Open the changelog?") then
    editor.openUrl(changelogUrl)
  end
end

command.define { name = "Throughline: About", icon = "info", run = function() throughline.about() end }

config.define("throughline.taskFolder", {
  description = "Folder holding task pages, such as Tasks/. The trailing slash is optional.",
  type = "string",
  default = "Tasks/",
  ui = { category = "Throughline", label = "Task folder", priority = 5 },
})

config.define("throughline.projectFolder", {
  description = "Folder holding project pages, such as Projects/. The trailing slash is optional.",
  type = "string",
  default = "Projects/",
  ui = { category = "Throughline", label = "Project folder", priority = 4 },
})

config.define("throughline.states", {
  description = "Task states in board order. Each has a `category`: backlog, planned, active, held, done or cancelled. States with the same `column` share a board column; a card dropped there takes the one marked `drop`. done and cancelled states share the Done column.",
  type = "array",
  default = {
    { state = " ",         label = "Planned",   category = "planned",   column = "To do", drop = true },
    { state = "BACKLOG",   label = "Backlog",   category = "backlog",   column = "To do" },
    { state = "DOING",     label = "Doing",     category = "active" },
    { state = "WAITING",   label = "Waiting",   category = "held",      column = "On hold" },
    { state = "BLOCKED",   label = "Blocked",   category = "held",      column = "On hold", drop = true },
    { state = "x",         label = "Done",      category = "done" },
    { state = "CANCELLED", label = "Cancelled", category = "cancelled" },
  },
  ui = { category = "Throughline", label = "States" },
})

config.define("throughline.projectStatuses", {
  description = "Project statuses, in the order the projects overview shows them. Each has a `category`: backlog, planned, started, paused, completed or canceled. A project page without `status:` counts as the first started status.",
  type = "array",
  default = {
    { status = "active",  label = "Active",  category = "started" },
    { status = "planned", label = "Planned", category = "planned" },
    { status = "paused",  label = "Paused",  category = "paused" },
    { status = "idea",    label = "Idea",    category = "backlog" },
    { status = "done",    label = "Done",    category = "completed" },
    { status = "dropped", label = "Dropped", category = "canceled" },
  },
  ui = { category = "Throughline", label = "Project statuses" },
})

config.define("throughline.updateDays", {
  description = "Days between project updates. An active project whose latest update is older shows as stale; older than twice this, as update missing.",
  type = "number",
  default = 7,
  ui = { category = "Throughline", label = "Update cadence (days)", priority = 3 },
})

config.define("throughline.upcomingDays", {
  description = "How many days ahead the Focus list's Upcoming section reaches.",
  type = "number",
  default = 7,
  ui = { category = "Throughline", label = "Upcoming (days)", priority = 2 },
})

--[==[ A folder setting, trimmed, with repeated slashes collapsed and with its
-- trailing slash, so "Projects" cannot match ProjectsOld/. Blank or "/" means
-- the default. These run on every render and tick: the normalised value is
-- kept until the setting itself changes. SilverBullet can run a second render
-- while this one waits inside a string function, so `raw` is set last: set
-- first, it told that render the value was ready while it was still nil. ]==]
local function folderSetting(key, default)
  local raw, value
  return function()
    local v = config.get(key, default)
    if v ~= raw then
      local text = (type(v) == "string" or type(v) == "number") and tostring(v) or ""
      local folder = string.gsub(string.match(text, "^%s*(.-)%s*$"), "/+", "/")
      if folder == "" or folder == "/" then folder = default
      elseif string.sub(folder, -1) ~= "/" then folder = folder .. "/" end
      value = folder
      raw = v
    end
    return value
  end
end
tl.taskFolder = folderSetting("throughline.taskFolder", "Tasks/")
tl.projectFolder = folderSetting("throughline.projectFolder", "Projects/")

-- A value from the index, a setting or a widget's option as text, whatever its
-- type: a list or link as it is written, in [ ]. nil stays nil.
function tl.textOf(v)
  if v == nil then return nil end
  local s = tostring(v)
  if type(v) == "table" then s = string.gsub(string.gsub(s, "{", "["), "}", "]") end
  return s
end

-- The same for an option that may be left out: nil also for false and "".
function tl.option(v)
  local s = v and tl.textOf(v)
  return s and s ~= "" and s or nil
end

--[==[ A setting that is a list of states or statuses, made safe to use: each entry
-- has its name (under `name`) and a label, as text. An entry without a name is
-- left out. That, a category that does not exist and a setting that is no list
-- (SilverBullet reports a wrong type but keeps the value) are said, each once
-- for as long as it is wrong.
-- `spare` is added when there is nowhere to put a task: when every state is a
-- closed one, or the list is empty. Read anew at every call: config.insert and
-- table.insert change the list in place, which cannot be told from the table. ]==]
function tl.listSetting(key, name, categories, spare)
  local said = {} -- what was wrong at the last call, as a set
  return function()
    local wrong, new = {}, {}
    -- `id` tells one mistake from another, when that is not the text
    local function odd(what, id)
      wrong[id or what] = true
      if not said[id or what] then table.insert(new, what) end
    end
    local v = config.get(key, {})
    if type(v) ~= "table" then
      odd("\"" .. tostring(v) .. "\" is not a list")
      v = {}
    end
    local out, open, nameless = {}, false, 0
    for i, e in ipairs(v) do
      if type(e) ~= "table" then e = { [name] = e } end
      local id = tl.option(e[name])
      if id then
        local entry = {}
        for k, x in pairs(e) do
          if x ~= "false" then entry[k] = x end -- closed and drop, given as text
        end
        entry[name] = id
        entry.label = tl.option(e.label) or (id == " " and "Planned" or id)
        entry.column = tl.option(e.column)
        -- a wrong category stays: it is none of those that mean something
        local cat = tl.option(e.category)
        if cat and not string.find(", " .. categories .. ",", ", " .. cat .. ",", 1, true) then
          odd("\"" .. cat .. "\", the category of " .. entry.label .. ", is not one of " .. categories)
        end
        entry.category = cat
        open = open or not (cat == "done" or cat == "cancelled"
          or not cat and (entry.closed or id == "x" or id == "CANCELLED"))
        table.insert(out, entry)
      else
        -- not known by its number, which another entry above it changes
        nameless = nameless + 1
        odd("entry " .. i .. " has no " .. name, nameless)
      end
    end
    said = wrong
    for _, what in ipairs(new) do pcall(editor.flashNotification, key .. ": " .. what, "error") end
    if not open then table.insert(out, 1, spare) end
    return out
  end
end
tl.states = tl.listSetting("throughline.states", "state", "backlog, planned, active, held, done, cancelled",
  { state = " ", label = "Planned", category = "planned", column = "To do" })
tl.projectStatuses = tl.listSetting("throughline.projectStatuses", "status",
  "backlog, planned, started, paused, completed, canceled", { status = "active", label = "Active", category = "started" })
-- the pickers' icon of a status, by category
tl.statusIcons = {
  backlog = "circle-dashed", planned = "circle", started = "circle-dot", paused = "circle-pause",
  completed = "circle-check", canceled = "circle-x",
}
-- A setting that is a number of days, at most 100 years; 7 when it is no number.
function tl.daySetting(key)
  local n = tonumber(config.get(key, 7))
  return n and n == n and math.max(0, math.min(36500, n)) or 7
end
function tl.updateDays() return tl.daySetting("throughline.updateDays") end
function tl.upcomingDays() return math.floor(tl.daySetting("throughline.upcomingDays")) end

-- Defining the custom states gives completion and SilverBullet's state picker.
for _, st in ipairs(tl.states()) do
  if st.state ~= " " and st.state ~= "x" then
    local cat = st.category or (st.closed and "done") or "planned"
    taskState.define { name = st.state, done = cat == "done" or cat == "cancelled" }
  end
end

--[==[ -------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------- ]==]

local function escapePattern(s)
  return (string.gsub(s, "%p", "%%%0"))
end

-- `[name="value"]` for a CSS selector, safe for any value: a page name or
-- column may hold `"` or `\`, which would make the selector invalid.
local function attrSelector(name, value)
  return "[" .. name .. '="' .. js.window.CSS.escape(value) .. '"]'
end

local function trim(s)
  return (string.gsub(string.gsub(s, "^%s+", ""), "%s+$", ""))
end

local function startsWith(s, prefix)
  return string.sub(s or "", 1, #prefix) == prefix
end

local function contains(list, value)
  for _, x in ipairs(list or {}) do
    if x == value then return true end
  end
  return false
end

local function sortedKeys(set)
  local out = {}
  for k in pairs(set) do table.insert(out, k) end
  table.sort(out)
  return out
end

local function basename(name)
  return string.match(name, "([^/]+)$") or name
end

-- Seconds, with milliseconds, since the page loaded; for measuring ages.
local function clock() return js.window.performance.now() / 1000 end

-- Text split into lines, without the empty string a final newline leaves.
local function splitLines(text)
  local ls = {}
  for line in string.gmatch((text or "") .. "\n", "([^\n]*)\n") do table.insert(ls, line) end
  if ls[#ls] == "" then table.remove(ls) end
  return ls
end

-- The start of a list item: its indentation, marker (-, *, + or a number)
-- and the space after it; nil when `line` is no list item.
local function itemMark(line)
  return string.match(line, "^[ \t]*[-*+][ \t]+") or string.match(line, "^[ \t]*%d+[.)][ \t]+")
end

-- how far `line` is indented, in columns: a tab goes to the next multiple of 4
local function indentOf(line)
  local lead = string.match(line, "^[ \t]*")
  if not string.find(lead, "\t", 1, true) then return #lead end
  local col = 0
  for i = 1, #lead do
    if string.sub(lead, i, i) == "\t" then col = col + 4 - col % 4 else col = col + 1 end
  end
  return col
end

-- `line` with `cols` columns of its indentation taken off
local function outdent(line, cols)
  if cols <= 0 then return line end
  local lead = string.match(line, "^[ \t]*")
  if not string.find(lead, "\t", 1, true) then return string.sub(line, math.min(cols, #lead) + 1) end
  local col, i = 0, 0
  while i < #lead and col < cols do
    i = i + 1
    if string.sub(lead, i, i) == "\t" then col = col + 4 - col % 4 else col = col + 1 end
  end
  return string.rep(" ", math.max(0, col - cols)) .. string.sub(line, i + 1)
end

-- whether `line` is a rule: three or more of -, * or _ and nothing else
local function isRule(line)
  local c = string.match(line, "^%s*([-*_])[-*_%s]*$")
  if not c then return false end
  local bare = string.gsub(line, "%s", "")
  return #bare >= 3 and bare == string.rep(c, #bare)
end

--[==[ Whether `line` starts a block of its own, so that it does not go on the
-- paragraph above it: blank, a list item, heading, quote, fence or rule. A
-- number other than 1 starts an item only in a numbered list (`numbered`);
-- elsewhere "1986. " is text. ]==]
local function startsBlock(line, numbered)
  -- most lines start with a letter
  if not string.find(line, "^%s*[-*+#>`~_%d]") then return not string.find(line, "%S") end
  if string.find(line, "^%s*[-*+][ \t]") then return true end
  if string.find(line, numbered and "^%s*%d+[.)][ \t]" or "^%s*1[.)][ \t]") then return true end
  return string.find(line, "^%s*#+ ") ~= nil or string.find(line, "^%s*>") ~= nil
    or string.find(line, "^%s*```+[^`]*$") ~= nil or string.find(line, "^%s*~~~") ~= nil or isRule(line)
end

-- whether `line` is an item of a numbered list
local function isNumbered(line) return string.find(line, "^[%s>]*%d+[.)][ \t]") ~= nil end

-- whether the list item at line `at` of `ls` is in a numbered list, itself or
-- by an item it is nested under
local function inNumbered(ls, at)
  if isNumbered(ls[at]) then return true end
  local need = indentOf(ls[at])
  for i = at - 1, 1, -1 do
    if need == 0 then return false end
    local l = ls[i]
    if itemMark(l) and indentOf(l) < need then
      if isNumbered(l) then return true end
      need = indentOf(l)
    elseif string.find(l, "^%S") and not string.find(ls[i - 1] or "", "%S") then
      -- text at the margin after a blank line ends the lists above it
      return false
    end
  end
  return false
end

--[==[ The last line of the list item that starts at line `at` of `ls`: with the
-- lines its text goes on over, and everything indented deeper, also after
-- blank lines. Blank lines after the last of those are not the item's. ]==]
local function itemEnd(ls, at)
  local indent, last = indentOf(ls[at]), at
  local numbered = inNumbered(ls, at)
  while ls[last + 1] and not startsBlock(ls[last + 1], numbered) do last = last + 1 end
  for i = last + 1, #ls do
    if string.find(ls[i], "%S") then
      if indentOf(ls[i]) <= indent then break end
      last = i
    end
  end
  return last
end

-- The page a list item starts with a link to, and its itemMark; nil for any
-- other line. With `quoted`, also in a > quote.
local function linkItem(line, quoted)
  if not string.find(line, "[[", 1, true) then return nil end
  local quote = quoted and string.match(line, "^[ \t]*>[ \t>]*") or ""
  local mark = itemMark(string.sub(line, #quote + 1))
  if not mark then return nil end
  local page = string.match(string.sub(line, #quote + #mark + 1), "^%[%[([^%]|]+)")
  return page, quote .. mark
end

--[==[ Per-browser memory (clientStore) for view choices: whether completed
-- projects and backlog cards show, and each Focus list's filter. Failures are ignored, since
-- losing a view choice is harmless. ]==]
local function storeGet(key)
  local ok, v = pcall(clientStore.get, key)
  if ok then return v end
end

local function storeSet(key, value)
  pcall(clientStore.set, key, value)
end

--[==[ What the user opened or folded in a widget: board cards, project cards,
-- the Done column and Focus sections, by key. SilverBullet rebuilds a widget
-- whenever data it read changes, Throughline's own writes included, so each
-- <details> is drawn from here as the user left it. A Lua global: reading it
-- does not itself cause a re-render. Kept until the browser tab reloads. ]==]
tl.openUI = tl.openUI or {}

-- the `open` attribute for the <details> remembered under `key`; `default`
-- when the user has not toggled it
local function openAttr(key, default)
  local v = tl.openUI[key]
  if v == nil then v = default end
  return v and "open" or nil
end

-- record a toggle of the <details> under `key`; only what differs from
-- `default` is kept
local function noteOpen(key, open, default)
  if open == (default or false) then tl.openUI[key] = nil else tl.openUI[key] = open end
end

--[==[ SilverBullet's picker over a list of { name =, description =, icon =, project = }
-- rows, all but the name optional: a Lucide icon's name, and a project's page for a
-- chip. Returns the chosen row, or nil when dismissed. ]==]
local function pick(title, rows)
  local row = { primary = "name" }
  for _, r in ipairs(rows) do
    if r.description then row.description = "description" end
    if r.icon then row.icon = function(o) return o.icon end end
    if r.project then
      row.decorations = function(o)
        return o.project and { { cssClass = "tl-chip", title = o.project, text = basename(o.project) } } or {}
      end
    end
  end
  return view.pick {
    title = title,
    source = function() return rows end,
    presentation = { row = row },
  }
end

local function pageExists(name)
  local ok, meta = pcall(space.getPageMeta, name)
  return ok and meta ~= nil
end

local function today()
  local ok, d = pcall(function() return os.date("%Y-%m-%d") end)
  if ok and d then return d end
  return "0000-00-00"
end

local months = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
-- "Dec 31"; what is no date stays as it is
local function shortDate(iso)
  if not tl.dateOf(iso) then return iso end
  local _, m, d = string.match(iso, "^(%d+)-(%d+)-(%d+)")
  return months[tonumber(m)] .. " " .. tonumber(d)
end

-- Days since 1970-01-01 for an ISO date, and back. Plain arithmetic, so it
-- does not depend on what os.time supports.
local function dayNumber(iso)
  local y, m, d = string.match(tostring(iso or ""), "^(%d%d%d%d)-(%d%d)-(%d%d)")
  if not y then return nil end
  y, m, d = tonumber(y), tonumber(m), tonumber(d)
  if m <= 2 then y = y - 1 end
  local era = math.floor(y / 400)
  local yoe = y - era * 400
  local doy = math.floor((153 * ((m + 9) % 12) + 2) / 5) + d - 1
  local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
  return era * 146097 + doe - 719468
end

local function isoOf(n)
  n = n + 719468
  local era = math.floor(n / 146097)
  local doe = n - era * 146097
  local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
  local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
  local mp = math.floor((5 * doy + 2) / 153)
  local d = doy - math.floor((153 * mp + 2) / 5) + 1
  local m = mp < 10 and mp + 3 or mp - 9
  local y = yoe + era * 400
  if m <= 2 then y = y + 1 end
  return string.format("%04d-%02d-%02d", y, m, d)
end

-- The day a value stands for, as an ISO date: 2026-12-31, also as 2026-1-5 or
-- with a time after it. nil for anything else, a day that does not exist included.
function tl.dateOf(v)
  local y, m, d, rest = string.match(tl.textOf(v) or "", "^%s*(%d%d%d%d)%-(%d%d?)%-(%d%d?)(.*)$")
  if not y or string.find(rest, "^[^%sT]") then return nil end
  local iso = y .. "-" .. string.sub("0" .. m, -2) .. "-" .. string.sub("0" .. d, -2)
  return isoOf(dayNumber(iso)) == iso and iso or nil
end

-- A progress value as a whole number from 0 to 100: 60, "60" or 60%; else nil.
function tl.percentOf(v)
  local n = string.match(tl.textOf(v) or "", "^%s*([-+]?%d+%.?%d*)%s*%%?%s*$")
  return n and math.max(0, math.min(100, math.floor(tonumber(n) + 0.5)))
end

local function addDays(iso, n) return isoOf(dayNumber(iso) + n) end

-- the Monday on or before a date
local function weekStart(iso)
  local n = dayNumber(iso)
  return isoOf(n - ((n + 3) % 7))
end

local function daysAgo(iso, now)
  local a, b = dayNumber(iso), dayNumber(now)
  if not a or not b then return nil end
  return b - a
end

local function ago(iso, now)
  local n = daysAgo(string.sub(tostring(iso or ""), 1, 10), now)
  if not n then return "never" end
  if n <= 0 then return "today" end
  if n == 1 then return "yesterday" end
  if n < 14 then return n .. " days ago" end
  if n < 60 then return math.floor(n / 7) .. " weeks ago" end
  return math.floor(n / 30) .. " months ago"
end

--[==[ "2h30m", "1h30", "1.5h", "1,5h", "45 min", "2" (hours) -> minutes; 0 for no
-- text. nil when any of it cannot be read, as in "1:30" or "about 2h", or can be
-- read in two ways: "1,000m". ]==]
tl.timeUnits = { h = 60, hr = 60, hrs = 60, hour = 60, hours = 60, m = 1, min = 1, mins = 1, minute = 1, minutes = 1 }
local function minutesOf(s)
  s = string.gsub(trim(string.lower(tl.textOf(s) or "")), "(%w)%.$", "%1")
  if string.find(s, "^[.,]%d") then s = "0" .. s end -- .5h
  if string.find(s .. " ", "[1-9]%d*,%d%d%d%D") then return nil end
  s = string.gsub(s, "(%d),(%d)", "%1.%2")
  local n = tonumber(s)
  local total, last = n and n * 60 or 0, nil
  if n then s = "" end
  while s ~= "" do
    local num, unit, rest = string.match(s, "^(%d+%.?%d*)%s*(%a*)[%s,+]*(.*)$")
    local minutes = num and tl.timeUnits[unit]
    -- the 30 of 1h30
    if unit == "" and rest == "" and last == 60 and not string.find(num, ".", 1, true) then minutes = 1 end
    if not minutes then return nil end
    total, last = total + tonumber(num) * minutes, minutes
    s = string.gsub(rest, "^and%s+", "")
  end
  return total - total == 0 and total or nil -- 1e400 is infinite
end

local function fmtMinutes(m)
  m = math.floor((m or 0) + 0.5)
  if m <= 0 then return "–" end
  local h, r = math.floor(m / 60), m % 60
  if h == 0 then return r .. "m" end
  if r == 0 then return h .. "h" end
  return h .. "h " .. r .. "m"
end

--[==[ -------------------------------------------------------------------------
-- States
--
-- A state is the text between the brackets of a task: " ", "x", "DOING".
-- What the library does with a state depends only on its category (backlog,
-- planned, active, held, done, cancelled), never on its name, so states can
-- be renamed or added in the configuration.
--------------------------------------------------------------------------- ]==]

local categoryLabels = {
  backlog = "Backlog", planned = "Planned", active = "Active",
  held = "On hold", done = "Done", cancelled = "Cancelled",
}
local categoryOrder = { "backlog", "planned", "active", "held", "done", "cancelled" }

--[==[ The configured states by name, and each state's category, cached until
-- the background tick clears the cache (once a second, so a changed
-- configuration shows within a second). The widgets ask for a state's
-- category several times per task, and reading the configuration each time
-- made the Focus list take most of a second to draw on a space with a few
-- hundred tasks. ]==]
function tl.stateTables()
  if not tl.stateCache then
    local by, list = {}, tl.states()
    for _, st in ipairs(list) do by[st.state] = st end
    tl.stateCache = { by = by, list = list, cat = {} }
  end
  return tl.stateCache
end
local stateTables = tl.stateTables

local function stateEntry(state)
  return stateTables().by[state]
end

-- for states configured without a category (a 0.0.1 configuration) or not
-- configured at all: the default states keep their usual meaning
local defaultCategories = {
  [" "] = "planned", x = "done", X = "done", BACKLOG = "backlog", DOING = "active",
  WAITING = "held", BLOCKED = "held", CANCELLED = "cancelled",
}

--[==[ The category a state belongs to, as configured. A configuration without
-- categories still works: `closed = true` reads as done, a default state name
-- as its default category, anything else as planned. ]==]
local function categoryFromConfig(state)
  local st = stateEntry(state)
  if st then
    if st.category then return st.category end
    if st.closed then return defaultCategories[state] == "cancelled" and "cancelled" or "done" end
  end
  return defaultCategories[state] or "planned"
end

function tl.categoryOf(state)
  local cache = stateTables().cat
  local cat = cache[state]
  if not cat then
    cat = categoryFromConfig(state)
    cache[state] = cat
  end
  return cat
end

-- The index's own `done` flag covers [x] only; taskState.define { done = true }
-- does not set it, so closed states come from the configuration.
function tl.isClosedState(state)
  local cat = tl.categoryOf(state)
  return cat == "done" or cat == "cancelled"
end

function tl.labelOf(state)
  local st = stateEntry(state)
  if st then return st.label or st.state end
  return state
end

-- Whether an open task's state is missing from the configuration: a typo, one
-- made up by hand, or one taken out of the settings while tasks were in it.
local function isUnknownState(state)
  return not stateEntry(state) and not tl.isClosedState(state)
end

-- The column of the first planned state, where tasks in unknown states show;
-- without a planned state, the first open one's. nil with no open state.
local function plannedColumn()
  local first
  for _, st in ipairs(stateTables().list) do
    local cat = tl.categoryOf(st.state)
    if cat == "planned" then return st.column or st.label end
    if not first and not tl.isClosedState(st.state) then first = st.column or st.label end
  end
  return first
end

--[==[ The board column a state belongs to: "closed" for closed states, else its
-- `column`, else its own label. An unknown state has no column, and a card
-- that is on no column is a lost task: it goes with the planned ones. ]==]
function tl.columnOf(state)
  if tl.isClosedState(state) then return "closed" end
  local st = stateEntry(state)
  if st then return st.column or st.label end
  return plannedColumn() or state
end

-- the state a card takes when dropped into a column from another one: the
-- column's state marked `drop = true`, else its first
function tl.columnState(column)
  if column == "closed" then return "x" end
  local first
  for _, st in ipairs(tl.states()) do
    if not tl.isClosedState(st.state) and (st.column or st.label) == column then
      if st.drop then return st.state end
      first = first or st.state
    end
  end
  return first
end

-- whether an index task object is finished (done or cancelled)
local function isClosed(t)
  return t.done or tl.isClosedState(t.state)
end

-- The category of an index task object: that of its state, but done for an open
-- one with a `done:` attribute.
function tl.taskCategory(t)
  if t.done and not tl.isClosedState(t.state) then return "done" end
  return tl.categoryOf(t.state)
end

-- The name the stylesheet knows a state by, for data-tl-state attributes:
-- " " and "x" are awkward in CSS selectors.
local function shownState(state)
  if state == " " then return "todo" end
  if state == "x" or state == "X" then return "done" end
  return state
end

-- The Lucide icon nearest to the one a state has on the page, for SilverBullet's pickers.
tl.stateIcons = {
  [" "] = "square", x = "square-check", X = "square-check", DOING = "loader-circle", WAITING = "clock",
  BLOCKED = "ban", CANCELLED = "circle-slash", BACKLOG = "circle-dashed",
}
function tl.stateIcon(state) return tl.stateIcons[state] or "square-dot" end

-- SilverBullet's picker over the configured states; `current` is the one the task has.
local function pickState(title, current)
  local rows = {}
  for _, st in ipairs(tl.states()) do
    table.insert(rows, {
      name = st.label, state = st.state, icon = tl.stateIcon(st.state),
      description = st.state == current and "current" or nil,
    })
  end
  return pick(title, rows)
end

-- Whether this is SilverBullet's own hidden browser, where the Lua an AI
-- sends over MCP runs. SilverBullet marks it.
local function hiddenBrowser()
  local runtime = js.window.sbRuntime
  return runtime ~= nil and runtime.headless == true
end

--[==[ The reason a function that asks something gives for not asking there, where
-- the question would wait until the call times out: it names the call `use`,
-- which asks nothing. nil in a user's browser. ]==]
local function unattended(use)
  if hiddenBrowser() then return "Nobody can answer a question here. Use " .. use end
end

--[==[ -------------------------------------------------------------------------
-- Pages
--------------------------------------------------------------------------- ]==]

--[==[ Read and write a page through the editor when it is the open one: writing an
-- open page behind the editor's back leaves a stale buffer that a later save
-- writes over the change. ]==]
function tl.read(page)
  if page == editor.getCurrentPage() then return editor.getText() end
  return space.readPage(page)
end

function tl.write(page, text)
  if page == editor.getCurrentPage() then
    if editor.getText() ~= text then editor.setText(text) end
  else
    space.writePage(page, text)
  end
end

-- The page the running widget is written on. In a page embedded in another,
-- or read rendered over MCP, that is not the page that is open.
local function widgetPage()
  local on = _CTX and (_CTX.sourcePage or _CTX.currentPage)
  return on and on.name or editor.getCurrentPage()
end

--[==[ Run `fn` once every earlier withPage on `page` is done. Reading a page,
-- changing the text and writing it are separate steps, and Space Lua runs
-- other code between them: without this, two changes made close together
-- both start from the same text and the second write drops the first. A
-- turn that takes more than 10 seconds is not waited for any longer; those
-- behind it still go one at a time.
-- `fn` must not call withPage for the same page. ]==]
local turns = {}
local function pause(ms)
  return js.new(js.window.Promise, function(resolve)
    js.window.setTimeout(function() resolve(true) end, ms)
  end)
end
local function withPage(page, fn)
  local q = turns[page]
  if not q then q = { last = 0, done = 0, since = clock() }; turns[page] = q end
  q.last = q.last + 1
  local mine = q.last
  while q.done < mine - 1 do
    pause(5)
    local now = clock()
    -- `since` is when the turn before the waiting ones started
    if q.done < mine - 1 and now - q.since > 10 then q.done, q.since = q.done + 1, now end
  end
  q.since = clock()
  local ok, a, b = pcall(fn)
  -- the editor saves an open page only after a moment; an AI reads it at once
  if hiddenBrowser() and page == editor.getCurrentPage() then pcall(editor.save) end
  if q.done < mine then q.done, q.since = mine, clock() end
  if q.done >= q.last and turns[page] == q then turns[page] = nil end
  if not ok then error(tostring(a), 0) end
  return a, b
end

--[==[ Run a write to `page`. `fn` reads the page itself and returns what its
-- caller needs, or nil and why it wrote nothing. An error (a failed write, or
-- object.update's "object moved" when the page changed between reading and
-- writing) comes back as nil and the reason; "object moved" first gets one
-- more try on the new text. ]==]
local function attempt(page, fn)
  return withPage(page, function()
    for _ = 1, 2 do
      local ok, a, b = pcall(fn)
      if ok then return a, b end
      local why = tostring(a)
      if not string.find(why, "object moved", 1, true) then return nil, why end
    end
    return nil, "The page kept changing. Nothing was changed."
  end)
end

--[==[ Change the lines of `page`: `fn` gets them and changes the table in place, or
-- returns false to leave the page alone. Keeps the page's line ends. Returns
-- the page's text before and after, both nil when nothing changed. ]==]
local function editLines(page, fn)
  return withPage(page, function()
    local text = tl.read(page) or ""
    local eol = string.find(text, "\r\n", 1, true) and "\r\n" or "\n"
    local ls = splitLines((string.gsub(text, "\r\n", "\n")))
    if fn(ls) == false then return nil end
    local new = table.concat(ls, eol) .. eol
    if new == text then return nil end
    tl.write(page, new)
    return text, new
  end)
end

--[==[ Report a write that failed: in a notification, and on the control `el`
-- that made it, which gets an outline and the reason as its tooltip until
-- it is used again or the widget is drawn again. With `quiet`, only the latter. ]==]
function tl.failed(el, why, quiet)
  if not quiet then editor.flashNotification(why, "error") end
  if not el then return end
  if not el.getAttribute("data-tl-failed") then
    el.setAttribute("data-tl-title", el.getAttribute("title") or "")
  end
  el.setAttribute("data-tl-failed", "1")
  el.setAttribute("title", why)
end

-- the control `el` worked this time: take the failure off it
function tl.clearFailed(el)
  if not el or not el.getAttribute("data-tl-failed") then return end
  local title = el.getAttribute("data-tl-title") or ""
  el.removeAttribute("data-tl-failed")
  el.removeAttribute("data-tl-title")
  if title ~= "" then el.setAttribute("title", title) else el.removeAttribute("title") end
end

--[==[ A task or project named in a notification: its title in quotes, cut
-- short when long. Notifications follow Linear: short, past tense, the
-- object named ("Write the brief" moved to Doing). ]==]
local function named(title)
  title = tostring(title or "")
  if #title > 40 then title = string.sub(title, 1, 39) .. "…" end
  return "\"" .. title .. "\""
end

--[==[ Say what a widget just changed on another page, with an Undo button that
-- runs `undo` (which writes the old value back and returns true when it
-- did; then `undone` is said, by default "Undone: " and `msg`). The notification shows for UNDO_MS; Throughline: Undo runs the same
-- undo for UNDO_WINDOW seconds, so it still works once the notification has
-- gone. Only the last change can be undone this way, and only once. A change
-- to the open page needs neither: it is in front of you, and Ctrl+Z undoes it. ]==]
local UNDO_MS = 8000
local UNDO_WINDOW = 30
local function changed(msg, undo, undone)
  local entry = { at = clock() }
  entry.run = function()
    if tl.lastUndo == entry then tl.lastUndo = nil end
    if entry.used then return end
    entry.used = true
    if undo() then editor.flashNotification(undone or ("Undone: " .. msg)) end
  end
  tl.lastUndo = entry
  editor.flashNotification(msg, "info", {
    timeout = UNDO_MS,
    actions = { { name = "Undo", run = function()
      tl.focusBackSoon()
      entry.run()
    end } },
  })
end

-- Throughline: Undo. Undoes the last change that offered Undo, if it was
-- made less than UNDO_WINDOW seconds ago.
function tl.undoLast()
  local u = tl.lastUndo
  tl.lastUndo = nil
  if not u or u.used or clock() - u.at > UNDO_WINDOW then
    editor.flashNotification("Nothing to undo")
    return
  end
  local at = js.window.document.activeElement
  local list = at and at.closest(".tl-focus-panel")
  u.run()
  if list then tl.holdFocus(list, at.closest(".tl-task")) end
end

--[==[ Write `state` into the task that starts at offset `pos` of `page` (its "-"
-- or "*"), whose text the caller read as `text`. object.update parses the
-- page again and writes only if a task in state `old` still starts there, so
-- a stale offset fails instead of changing another line. On the open page it
-- is one undoable edit.
--
-- It cannot find every task: one with a $anchor goes by that name instead of
-- its offset, and an indented one starts elsewhere for the index. When the
-- page still is what the caller read, the offset is right and the state is
-- written here. It is not asked at all for an $anchor, nor on a page with
-- CRLF line ends, where it counts each as one character and writes in the
-- wrong place.
--
-- A task that is closed or opened again gets or loses its date in the same write
-- (tl.stateEdit), which is of the page's text. Then it returns that edit, for an
-- Undo. `dates` are the dates to write instead (an Undo of an edited task). ]==]
local function writeState(page, pos, old, state, text, dates)
  local edit = tl.stateEdit(text, pos + 1, state, dates)
  if edit then
    -- typed in while this was worked out: `attempt` starts again
    if tl.read(page) ~= text then error("object moved", 0) end
    tl.write(page, string.sub(text, 1, pos) .. edit.now .. string.sub(text, pos + #edit.was + 1))
    return edit
  end
  local line = string.match(text, "^[^\n]*", pos + 1)
  if not string.find(text, "\r\n", 1, true) and not string.find(line, "%s%$[%a_]") then
    local ok, err = pcall(function()
      object.update({ page = page, ref = page .. "@" .. pos, tag = "task", state = old }, { state = state })
    end)
    if ok then return end
    err = tostring(err)
    if not string.find(err, "object moved", 1, true) or tl.read(page) ~= text then error(err, 0) end
  end
  local open = string.find(text, "[", pos + 1, true)
  if not open or string.sub(text, open, open + #old + 1) ~= "[" .. old .. "]" then
    error("object moved", 0)
  end
  tl.write(page, string.sub(text, 1, open) .. state .. string.sub(text, open + #old + 1))
end

--[==[ The `[key: value]` attributes in `text`, in order:
-- { key =, value =, from =, to = }, the value as written. A value ends at the
-- "]" that closes it, so links, lists and quoted text inside stay whole; when
-- none does, at the first "]". Inline code, comments, links and what follows
-- a backslash, \[due: x], are not attributes, as they are not for the index. ]==]
local function attrsIn(text)
  local out = {}
  if not string.find(text, "%[[%w_]+:") then return out end
  local scan = text
  if string.find(text, "`", 1, true) then
    scan = string.gsub(text, "(`+)(.-)%1", function(ticks, code)
      return string.rep("x", 2 * #ticks + #code)
    end)
  end
  if string.find(scan, "<!--", 1, true) then
    scan = string.gsub(scan, "<!%-%-.-%-%->", function(c) return string.rep("x", #c) end)
  end
  local at = 1
  while true do
    local s = string.find(scan, "[", at, true)
    if not s then return out end
    local _, e, key = string.find(scan, "^%[([%w_]+):", s)
    local _, link = string.find(scan, "^%[%[[^%]|]+%]%]", s)
    if not link then _, link = string.find(scan, "^%[%[[^%]|]+|[^%]]*%]%]", s) end
    at = (link or e or s) + 1
    -- the second bracket of [[page: name opens no attribute
    if key and not (s > 1 and string.find(string.sub(scan, s - 1, s - 1), "[%[\\]")) then
      local depth, p, to = 1, e + 1, nil
      while true do
        local b = string.find(scan, "[%[%]\"]", p)
        if not b then break end
        local c = string.sub(scan, b, b)
        p = b + 1
        if c == "[" then
          depth = depth + 1
        elseif c == "]" then
          depth = depth - 1
          if depth == 0 then to = b; break end
        elseif string.find(string.sub(scan, e, b - 1), "[:,%[]%s*$") then
          -- a quoted value or list entry: skip to its closing quote
          local close = string.find(scan, "\"", p, true)
          if close then p = close + 1 end
        end
      end
      to = to or string.find(scan, "]", e + 1, true)
      if not to then return out end
      if string.sub(scan, to + 1, to + 1) ~= "(" then
        table.insert(out, { key = key, value = trim(string.sub(text, e + 1, to - 1)), from = s, to = to })
      end
      at = to + 1
    end
  end
end

-- `text` with the characters `from` to `to` (an attribute) taken out, along
-- with the space before it, or the whole line when nothing else is on it.
local function cutOut(text, from, to)
  while from > 1 and string.find(string.sub(text, from - 1, from - 1), "[ \t]") do from = from - 1 end
  local lineStart = from == 1 or string.sub(text, from - 1, from - 1) == "\n"
  if lineStart then
    local after = string.sub(text, to + 1)
    if from > 1 and (after == "" or string.find(after, "^[ \t]*\r?\n")) then
      from = from - 1
      if string.sub(text, from - 1, from - 1) == "\r" then from = from - 1 end
      to = to + #string.match(after, "^[ \t]*")
    else
      -- keep the line's indentation, drop the space after the attribute
      from = from + #string.match(string.sub(text, from), "^[ \t]*")
      to = to + #string.match(after, "^[ \t]*")
    end
  end
  return string.sub(text, 1, from - 1) .. string.sub(text, to + 1)
end

-- `text` without its attributes
local function withoutAttrs(text)
  local found = attrsIn(text)
  for i = #found, 1, -1 do text = cutOut(text, found[i].from, found[i].to) end
  return text
end

--[==[ The pages tagged #project, as a set. Kept until a page is indexed or deleted, a
-- minute at most, as every title with a link asks. Through an event's listener,
-- so that no widget is drawn again for it (see tl.partOf). A page may be indexed
-- while the query runs: `projectTurn` has moved on then, and the set is not kept. ]==]
tl.projectTurn = 0
function tl.projectPages()
  if not tl.projectSet or clock() - tl.projectSet.at > 60 then
    local turn = tl.projectTurn
    local set = event.dispatch("throughline:projects")[1] or {}
    -- the same table while they are the same pages: see tl.plainText
    local names = table.concat(sortedKeys(set), "\n")
    if tl.projectNames and tl.projectNames.text == names then set = tl.projectNames.set end
    tl.projectNames = { text = names, set = set }
    if turn == tl.projectTurn then tl.projectSet = { at = clock(), has = set } end
    return set
  end
  return tl.projectSet.has
end
event.listen {
  name = "throughline:projects",
  run = function()
    local set = {}
    for _, p in ipairs(tl.projectList()) do set[p.name] = true end
    return set
  end,
}

-- Where each line of `ls` starts in the text they are from, and one more for the end.
function tl.lineStarts(ls)
  local out = { 1 }
  for i, l in ipairs(ls) do out[i + 1] = out[i] + #l + 1 end
  return out
end

-- how many columns the space after list marker `mark` takes, when that is at column
-- `col`: a tab goes to the next multiple of 4
function tl.markGap(mark, col)
  local marker, space = string.match(mark, "^(%S+)(%s+)$")
  if not string.find(space, "\t", 1, true) then return #space end
  return indentOf(string.rep(" ", col + #marker) .. space) - col - #marker
end

--[==[ `text` with all that is code or in an HTML comment blanked out, for finding the
-- links someone means; every other character keeps its place. It takes a whole
-- page, as a line does not tell that it is in a code block. A fence that is never
-- closed goes on to the end, as for the index; a comment or a backtick that is
-- never closed hides nothing. `cols` are the list items a line can be in, by the
-- column where their text starts, as in taskLineIn. ]==]
function tl.wordsOf(text)
  if not string.find(text, "[[", 1, true) then return text end
  local ls = splitLines(text)
  local starts, cols, out, kept = tl.lineStarts(ls), {}, {}, 1
  local unclosed = false -- whether no comment ends any more from here on
  local function blank(from, to)
    table.insert(out, string.sub(text, kept, from - 1))
    table.insert(out, (string.gsub(string.sub(text, from, to), "[^\r\n]", " ")))
    kept = to + 1
  end
  local function base() return cols[#cols] or 0 end
  local function stop(i) return starts[i + 1] - 2 end
  -- where `pattern` is from `p` up to `to`; in all of a long text it takes long
  local function find(pattern, p, to)
    local s, e = string.find(string.sub(text, p, to), pattern)
    if not s then return nil end
    return s + p - 1, e + p - 1
  end
  -- the last line of the text on line `i`
  local function textEnd(i)
    local numbered = isNumbered(ls[i])
    if string.find(ls[i], "^%s*#+ ") then return i end
    while ls[i + 1] and (not startsBlock(ls[i + 1], numbered)
      or string.find(ls[i + 1], "%S") and indentOf(ls[i + 1]) - base() >= 4) do i = i + 1 end
    return i
  end
  -- the last line of the fence `tick` that opens on line `i`
  local function fenceEnd(i, tick)
    local quoted = string.find(ls[i], "^%s*>") ~= nil
    for j = i + 1, #ls do
      local l = ls[j]
      if quoted and not string.find(l, "^%s*>") or string.find(l, "%S") and indentOf(l) < base() then return j - 1 end
      local close = string.match(l, "^[%s>]*([`~]+)%s*$")
      if close and startsWith(close, tick) then return j end
    end
    return #ls
  end
  -- The end of the comment at `p` on line `i`, in text up to line `last`. One that
  -- starts its line can have blank lines in it, but ends with its list item.
  local function commentEnd(p, i, last)
    if unclosed then return nil end
    local _, close = string.find(text, "-->", p + 4, true)
    unclosed = not close
    if not close or close <= stop(last) then return close end
    local before = string.sub(text, starts[i], p - 1)
    if string.find(before, "[^%s>]") and itemMark(before) ~= before then return nil end
    for j = i + 1, #ls do
      if starts[j] > close then break end
      if string.find(ls[j], "%S") and not string.find(ls[j - 1], "%S") and indentOf(ls[j]) < base() then return nil end
    end
    return close
  end
  -- the text on the lines `i` to `last`, from `p` on; returns its last line, which
  -- a comment can move
  local function inline(p, i, last)
    while true do
      local at = find("[`<\\]", p, stop(last))
      if not at then return last end
      while stop(i) < at do i = i + 1 end
      local c = string.sub(text, at, at)
      p = at + 1
      if c == "\\" then
        -- \` is no code; blanked, as attrsIn takes it for code
        if string.sub(text, at + 1, at + 1) == "`" then blank(at + 1, at + 1) end
        p = at + 2
      elseif c == "`" then
        local ticks = string.match(string.sub(text, at, stop(last)), "^`+")
        local to, q = at + #ticks - 1, at + #ticks
        while true do
          local from, e = find("`+", q, stop(last))
          if not from then break end
          if e - from + 1 == #ticks then to = e; break end
          q = e + 1
        end
        blank(at, to)
        p = to + 1
      elseif string.sub(text, at, at + 3) == "<!--" then
        local to = commentEnd(at, i, last) or at + 3
        blank(at, to)
        p = to + 1
        if to > stop(last) then
          while stop(i) < to do i = i + 1 end
          last = textEnd(i)
        end
      end
    end
  end
  local i = 1
  if string.find(text, "^%-%-%-\r?\n") then -- frontmatter
    for j = 2, #ls do
      if string.find(ls[j], "^%-%-%-%s*$") then i = j + 1; break end
    end
  end
  while i <= #ls do
    local l, last = ls[i], i
    if string.find(l, "%S") then
      while #cols > 0 and indentOf(l) < base() do table.remove(cols) end
      local p, code = starts[i] + #string.match(l, "^[ \t]*"), indentOf(l) - base() >= 4
      local col = indentOf(l)
      while not code do -- the markers it starts with: "- - text"
        local rest = string.sub(text, p, stop(i))
        local mark = not isRule(rest) and itemMark(rest .. " ")
        if not mark then break end
        local gap, bare = tl.markGap(mark, col), #mark >= #rest
        code = gap > 4 and not bare
        col = col + #string.match(mark, "^%S+") + ((code or bare) and 1 or gap)
        table.insert(cols, col)
        p = p + #mark
        if bare then break end
      end
      local rest = string.gsub(string.sub(text, p, stop(i)), "^>[%s>]*", "")
      local tick = string.match(rest, "^(```+)[^`]*$") or string.match(rest, "^(~~~+)")
      if code then
        blank(p, stop(i))
      elseif tick then
        last = fenceEnd(i, tick)
        blank(p, stop(last))
      else
        last = inline(p, i, textEnd(i))
      end
    end
    i = last + 1
  end
  table.insert(out, string.sub(text, kept))
  return table.concat(out)
end

-- The page a link's target names: without a heading, position or anchor on it, and
-- "/Projects/Website" and "Projects/Website.md" are Projects/Website, as in SilverBullet.
function tl.pageOf(target)
  return (string.gsub(string.match(target, "^/?([^#@$]*)"), "%.md$", ""))
end

-- Whether `text`, from tl.wordsOf, links to `page`. The index has no link that is in an
-- attribute, so one in [project: [[...]]] does not put a task on a board.
function tl.linksTo(text, page)
  for target in string.gmatch(withoutAttrs(text), "%[%[([^%]|]+)") do
    if tl.pageOf(target) == page then return true end
  end
  return false
end

--[==[ Task text without attributes, for titles, aliases and slugs. A link shows by its
-- alias or else by the last part of its name; one to a project without an alias
-- says where the task belongs and is left out, as is an embed, `![[shot.png]]`.
--
-- The titles of all tasks are asked for at once, and most have a link, to their project:
-- what a text with a link gives is kept, for as long as the projects are the same. ]==]
tl.titles = {}
function tl.plainText(text)
  text = text or ""
  -- most task text has no brackets at all; skip the patterns then
  if not string.find(text, "[", 1, true) then return trim(string.gsub(text, "%s+", " ")) end
  if not string.find(text, "[[", 1, true) then return trim(string.gsub(withoutAttrs(text), "%s+", " ")) end
  local kept, folder, projects = tl.titles, tl.projectFolder(), tl.projectPages()
  if kept.folder ~= folder or kept.projects ~= projects or kept.n > 20000 then
    kept = { folder = folder, projects = projects, n = 0, of = {} }
    tl.titles = kept
  end
  local title = kept.of[text]
  if title then return title end
  local s = string.gsub(withoutAttrs(text), "!%[%[[^%]]*%]%]", "")
  s = string.gsub(s, "%[%[[^%]|]*|([^%]]*)%]%]", "%1")
  if string.find(s, "[[", 1, true) then
    s = string.gsub(s, "%[%[([^%]]*)%]%]", function(link)
      local name = tl.pageOf(link)
      if projects[name] or startsWith(name, folder) then return "" end
      return basename(name)
    end)
  end
  title = trim(string.gsub(s, "%s+", " "))
  kept.of[text], kept.n = title, kept.n + 1
  return title
end

-- The title a task shows by: its text, or the name of its page when that is blank
-- or only links to projects and embeds. A blank title is nothing to see or click.
function tl.titleText(text, page)
  local title = tl.plainText(text)
  return title ~= "" and title or basename(page)
end

-- The link to task page `page` with its title, for a list item. "]]" in the
-- title, or a "]" at its end, would end the link too early.
function tl.linkTo(page, title)
  title = string.gsub(string.gsub(title, "%]%]", "] ]"), "%]%]", "] ]")
  return "[[" .. page .. "|" .. string.gsub(title, "%]$", "] ") .. "]]"
end

-- What a new task page starts with: task pages stay out of the page tree, as
-- the projects are where they show.
local TASK_PAGE_FRONTMATTER = "---\npageDecoration:\n  tree:\n    hide: true\n---\n"

--[==[ Write a new task page `name` holding `body`: its task line and anything
-- under it. object.createPage refuses a name taken since it was chosen,
-- where space.writePage would write over that page. ]==]
local function createTaskPage(name, body)
  object.createPage(name, {}, TASK_PAGE_FRONTMATTER .. body)
end

-- The text typed for a new task, trimmed, or nil: blank, or nothing left
-- once attributes, embeds and links to projects are taken out, which is said.
local function newTaskText(text)
  if not text or trim(text) == "" then return nil end
  text = trim(text)
  if tl.plainText(text) == "" then
    editor.flashNotification("Give the task some text first", "error")
    return nil
  end
  return text
end

-- Whether `page` is a project: in the project folder, or tagged #project
-- anywhere else.
local function isProject(page)
  if startsWith(page, tl.projectFolder()) then return true end
  for _, p in ipairs(tl.projectList()) do
    if p.name == page then return true end
  end
  return false
end

-- Why `project`, given as an argument, cannot be written to, or nil. Not
-- asked of the index alone: a project made a moment ago may not be in it yet.
local function projectProblem(project)
  if not project or not pageExists(project) then
    return "No page " .. tostring(project) .. ". Give the project's full page name"
  end
  if not isProject(project) then return project .. " is not a project" end
end

--[==[ The first project linked in `text`, from tl.wordsOf, else the one in its `project:`
-- attribute (the last one written counts, as for the index), or nil. A link in any
-- other attribute, such as `blockedBy`, does not say where a task belongs. ]==]
local function projectIn(text)
  local seen = {} -- a long text can link the same pages often
  local function first(s)
    for target in string.gmatch(s, "%[%[([^%]|]+)") do
      if not seen[target] then
        local name = tl.pageOf(target)
        if isProject(name) then return name end
        seen[target] = true
      end
    end
    return nil
  end
  text = text or ""
  local found = first(withoutAttrs(text))
  if found then return found end
  for _, a in ipairs(attrsIn(text)) do
    if a.key == "project" then found = first(a.value) or found end
  end
  return found
end

--[==[ -------------------------------------------------------------------------
-- Task pages
--
-- A task page's task is the first top-level task on it; the rest of the page
-- is notes and subtasks. In the code that task is the page's "source": every
-- projection of the page shows the source's state. Reading and writing its
-- state and its `[key: value]` attributes happens here.
--------------------------------------------------------------------------- ]==]

--[==[ States Throughline wrote in the last few seconds: page -> { state, at }.
-- SilverBullet's index catches up with a write only after a moment. Until it
-- shows the new state, or 20 seconds pass, these win over the index; without
-- them an icon flips back to the old state right after a change. ]==]
tl.pending = tl.pending or {}
-- the same for due dates set from the task form: page -> { due, at }
tl.pendingDue = tl.pendingDue or {}
-- Task pages deleted moments ago, whose page goes once its Undo is no
-- longer offered: page -> true. The widgets leave them out meanwhile.
tl.deleting = tl.deleting or {}
-- pages deleted since Throughline was loaded, page -> true
tl.gonePages = tl.gonePages or {}
-- What each of those deletes was started with: page -> { title, text, pages }.
-- Its timer acts only while this is still its own, not one started after it.
tl.deleteRuns = tl.deleteRuns or {}

--[==[ Forget what Throughline wrote on task page `page` once the page says
-- something else: Ctrl+Z, a hand edit, a change from elsewhere. Returns true
-- when something was forgotten. ]==]
function tl.checkPending(page)
  local st, due = tl.pending[page], tl.pendingDue[page]
  if st and clock() - st.at > 20 then st, tl.pending[page] = nil, nil end
  if due and clock() - due.at > 20 then due, tl.pendingDue[page] = nil, nil end
  if not st and not due then return false end
  local ok, text = pcall(tl.read, page)
  if not ok or not text then return false end
  local is, isDue = tl.stateAndDue(text)
  -- compared with what is there now: another change can come during the read
  local other
  if st and is ~= st.state and tl.pending[page] == st then other, tl.pending[page] = true, nil end
  if due and isDue ~= due.due and tl.pendingDue[page] == due then other, tl.pendingDue[page] = true, nil end
  if other then tl.stateMap = nil end
  return other == true
end

local function pendingState(page, indexed)
  local p = tl.pending[page]
  if not p then return indexed end
  if indexed == p.state or clock() - p.at > 20 then
    tl.pending[page] = nil
    return indexed
  end
  return p.state
end

--[==[ Make the dates and the progress of task `t` ones the rest can rely on: an ISO
-- date and a number from 0 to 100, or nil. The index has them in any type, as
-- they were written. What was written in another way, [due: next week],
-- [due: 2026-12-25 14:00] or [progress: 60%], is in t.written under its key. ]==]
tl.attrReaders = { due = tl.dateOf, scheduled = tl.dateOf, progress = tl.percentOf,
  completed = tl.dateOf, cancelled = tl.dateOf, lastCompleted = tl.dateOf }
--[==[ The index reads an unquoted date as YAML does, which turns a day that does not
-- exist into another: [due: 2026-13-45] comes as 2027-02-14. `v` is the index's
-- value of `key`; returns what the task's `text` says where that differs. ]==]
function tl.writtenDate(text, key, v)
  if string.find(text, key .. ": " .. v, 1, true) then return v end -- most dates
  local found
  for _, a in ipairs(attrsIn(text)) do
    if a.key == key then found = a.value end
  end
  if not found then return v end
  return string.match(found, '^"(.*)"$') or string.match(found, "^'(.*)'$") or found
end

-- the dates seen that need nothing, as a set: most dates come again and again
tl.plainDates = {}
function tl.cleanAttrs(t)
  local written
  if t.due == nil and t.scheduled == nil and t.progress == nil
    and t.completed == nil and t.cancelled == nil and t.lastCompleted == nil then -- most tasks
    t.written = nil
    return t
  end
  for key, read in pairs(tl.attrReaders) do
    local v = t[key]
    if key ~= "progress" and type(v) == "string" and type(t.text) == "string" then
      v = tl.writtenDate(t.text, key, v)
      t[key] = v
    end
    if v ~= nil and (key == "progress" or not tl.plainDates[v]) then
      local text = tl.textOf(v)
      t[key] = read(text)
      if key ~= "progress" and t[key] == v then tl.plainDates[v] = true end
      if text ~= "" and text ~= tostring(t[key]) then
        written = written or {}
        written[key] = text
      end
    end
  end
  t.written = written
  return t
end

-- What to say of a value from t.written that could not be read.
function tl.oddNote(key, text)
  return "[" .. key .. ": " .. text .. "] is not " ..
    (key == "repeat" and "an interval such as weekly, 3d or 2w" or key == "progress" and "a number from 0 to 100" or "a date such as " .. today())
end

--[==[ `list`, tasks from the index, made safe to use. An attribute in a task's
-- text takes the place of the index's own field of that name: [name: 7] is
-- the task's name, a number, and [tags: home] its tags, no longer a list.
-- A task whose page or position cannot be told any more is left out. A link to
-- a heading or a place on a page counts as one to the page.
--
-- index.tasks() also returns whatever else is tagged #task: pages,
-- paragraphs, list items, headings, table rows. Those have no state and some
-- no page, so every query on it asks for `_.tag == "task"`, the kind of object.
--
-- Most of this is asked of thousands of tasks at a time, and a call costs more than
-- a comparison: so what a task lacks is not looked into, and the page of a link
-- is worked out once. ]==]
tl.linkPages = {}
local function cleanTasks(list)
  local out, linkPages = {}, tl.linkPages
  for _, t in ipairs(list) do
    if type(t.page) ~= "string" then t.page = string.match(tostring(t.ref), "^(.+)@%d+$") end
    if type(t.pos) ~= "number" then t.pos = t.range and t.range[1] end
    if t.page and t.pos then
      if type(t.state) ~= "string" then t.state = tostring(t.state or " ") end
      if type(t.name) ~= "string" then t.name = tostring(t.name or "") end
      local links, tags = t.links, t.tags
      if links and type(links) ~= "table" then links, t.links = nil, nil end
      if tags and type(tags) ~= "table" then tags = { tags }; t.tags = tags end
      if links then
        for i, v in ipairs(links) do
          local page = linkPages[v]
          if not page then
            page = tl.pageOf(type(v) == "string" and v or tl.textOf(v))
            linkPages[v] = page
          end
          if page ~= v then links[i] = page end
        end
      end
      if tags then
        for i, v in ipairs(tags) do
          if type(v) ~= "string" then tags[i] = tl.textOf(v) end
        end
      end
      if t.due ~= nil or t.scheduled ~= nil or t.progress ~= nil or t.completed ~= nil
        or t.cancelled ~= nil or t.lastCompleted ~= nil or t.written ~= nil then tl.cleanAttrs(t) end
      out[#out + 1] = t
    end
  end
  return out
end

--[==[ -------------------------------------------------------------------------
-- What the index has, kept between draws
--
-- Asking the index for all tasks takes about a quarter of a second in a space with
-- 5000 of them, most of it to read them from the browser's database, which SilverBullet
-- does again after every write. So the answer is kept, by page, and after a page was
-- indexed only that page is read again. The same for the pages with a `partOf`, the
-- items with a `time` and the headings with a `health`.
--
-- The tasks are shared by everything that asks: they are not to be changed. What is
-- different for a while, the state Throughline just wrote, goes into a copy (tl.sources).
--------------------------------------------------------------------------- ]==]

-- `turn` goes up each time a page is indexed or deleted, here or in another tab of
-- this browser; `changedAt` is the turn of each page's last time.
tl.turn = 0
tl.changedAt = {}
tl.reading = {} -- kind -> what is being asked now
tl.known = {} -- kind -> { turn =, at =, made =, pages = (page -> its objects), all =, names = }
tl.knownFor = 900 -- seconds until all is asked again, in case an event was missed

--[==[ `ask` is for SilverBullet, which draws a widget again when something changes that it
-- asked the index for; nothing for partOf (see tl.partOf). `all` gets every object,
-- `keep` tells whether one read on its own belongs to those. ]==]
tl.kinds = {
  task = {
    tag = "task", clean = cleanTasks,
    ask = function() return index.tasks() end,
    all = function() return query[[from index.tasks() where _.tag == "task"]] end,
    keep = function(o) return o.tag == "task" end,
  },
  partOf = {
    tag = "page",
    all = function() return query[[from index.pages() where _.partOf]] end,
    keep = function(o) return o.partOf end,
  },
  time = {
    tag = "item", clean = cleanTasks,
    ask = function() return index.tag("item") end,
    all = function() return query[[from index.tag "item" where _.time]] end,
    keep = function(o) return o.time end,
  },
  health = {
    tag = "header",
    ask = function() return index.headers() end,
    all = function() return query[[from h = index.headers() where h.health]] end,
    keep = function(o) return o.health end,
  },
}

-- Page `page` was indexed, or deleted when `gone`.
function tl.pageChanged(page, gone)
  tl.gonePages[page] = gone and true or nil
  tl.turn = tl.turn + 1
  tl.changedAt[page] = tl.turn
end

-- The pages changed after turn `turn`, as a list; nil when there are more than `most`.
function tl.changedSince(turn, most)
  local out = {}
  if turn == tl.turn then return out end
  for page, at in pairs(tl.changedAt) do
    if at > turn then
      out[#out + 1] = page
      if #out > most then return nil end
    end
  end
  return out
end

--[==[ The objects of `kind` on `page`, read from where SilverBullet keeps its index:
-- { "ridx", page, tag, ref } for each object, and the object under { "idx", tag, ref,
-- page }. That takes a millisecond or two, where a query goes through every object
-- there is. How it is kept is SilverBullet's own business, so it is only relied on once
-- tl.checkStored found the same there as the index says. ]==]
function tl.stored(kind, page)
  local keys, found = {}, {}
  for _, e in ipairs(datastore["query"]({ prefix = { "ridx", page, kind.tag } })) do
    keys[#keys + 1] = { "idx", kind.tag, e.key[4], page }
  end
  if #keys == 0 then return found end
  local got = datastore.batchGet(keys)
  for i = 1, #keys do
    local o = got[i]
    if o and kind.keep(o) then found[#found + 1] = o end
  end
  return kind.clean and kind.clean(found) or found
end

--[==[ Whether tl.stored can be relied on: asked of a page with several tasks, until it
-- was found right once. Three times wrong, as when that page is indexed meanwhile, and
-- it is not asked again. A `metatable` for tasks in the settings is only put on by the
-- index. ]==]
tl.storedOk, tl.storedTries = nil, 0
function tl.checkStored(known)
  if tl.storedOk or tl.storedTries >= 3 then return end
  for page, list in pairs(known.pages) do
    if #list > 1 then
      tl.storedTries = tl.storedTries + 1
      pcall(function()
        for _, tag in ipairs({ "task", "page", "item", "header" }) do
          if config.get({ "tags", tag, "metatable" }, nil) then
            tl.storedTries = 3
            return
          end
        end
        local got, want = {}, {}
        for _, t in ipairs(tl.stored(tl.kinds.task, page)) do got[#got + 1] = t.pos .. "\t" .. t.state .. "\t" .. t.name end
        for _, t in ipairs(list) do want[#want + 1] = t.pos .. "\t" .. t.state .. "\t" .. t.name end
        table.sort(got)
        table.sort(want)
        tl.storedOk = #got > 0 and table.concat(got, "\n") == table.concat(want, "\n")
      end)
      return
    end
  end
end

-- `list`, objects of `kind`, by page: page -> list, in the order they have there.
function tl.byPage(kind, list)
  local pages, mixed = {}, {}
  for _, o in ipairs(list) do
    local page = kind.tag == "page" and o.name or o.page
    if page and not tl.gonePages[page] then
      local on = pages[page]
      if not on then
        pages[page] = { o }
      else
        if o.pos and on[#on].pos and o.pos < on[#on].pos then mixed[page] = on end
        on[#on + 1] = o
      end
    end
  end
  for _, on in pairs(mixed) do table.sort(on, function(a, b) return (a.pos or 0) < (b.pos or 0) end) end
  return pages
end

-- Everything of kind `name`, up to date: see tl.known.
function tl.indexed(name)
  local kind, known, now = tl.kinds[name], tl.known[name], tl.turn
  if kind.ask then kind.ask() end
  local changed
  if known and clock() - known.at < tl.knownFor then
    if known.turn == now then return known end
    changed = tl.changedSince(known.turn, 50)
  end
  if changed and not tl.storedOk and #changed > 0 then
    -- one query for all of them
    if name == "task" then
      local set, got = {}, nil
      for _, page in ipairs(changed) do set[page] = true end
      got = tl.byPage(kind, cleanTasks(query[[from index.tasks() where _.tag == "task" and set[_.page] == true]]))
      for i, page in ipairs(changed) do changed[i] = { page = page, list = got[page] } end
    else
      changed = nil
    end
  elseif changed then
    for i, page in ipairs(changed) do
      local list = not tl.gonePages[page] and tl.byPage(kind, tl.stored(kind, page))[page] or nil
      changed[i] = { page = page, list = list }
    end
  end
  if changed then
    known = tl.known[name]
    -- while this read, another call can have read what came after
    if known and known.turn > now then return known end
  end
  if changed and known then
    for _, c in ipairs(changed) do known.pages[c.page] = c.list end
    known.turn, known.all, known.names = now, nil, nil
    return known
  end
  -- As a page opens a dozen things ask at once, before the first has its answer: they
  -- wait for that one. Not for long, should it fail.
  local reading = tl.reading[name]
  if reading then
    for _ = 1, 500 do
      pause(10)
      if tl.reading[name] ~= reading then return tl.indexed(name) end
    end
  end
  reading = {}
  tl.reading[name] = reading
  local ok, pages = pcall(function()
    local list = kind.all()
    return tl.byPage(kind, kind.clean and kind.clean(list) or list)
  end)
  if tl.reading[name] == reading then tl.reading[name] = nil end
  if not ok then error(pages) end
  known = tl.known[name]
  if known and known.turn > now then return known end
  tl.made = (tl.made or 0) + 1
  known = { turn = now, at = clock(), made = tl.made, pages = pages }
  tl.known[name] = known
  if name == "task" then tl.checkStored(known) end
  return known
end

-- The pages in `known`, from tl.indexed, in the order of their names.
function tl.pageNames(known)
  if known.names then return known.names end
  local turn, names = known.turn, {}
  for page in pairs(known.pages) do names[#names + 1] = page end
  table.sort(names)
  if known.turn == turn then known.names = names end
  return names
end

-- Every object of kind `name`, by page and place.
function tl.allOf(name)
  local known = tl.indexed(name)
  if known.all then return known.all end
  local turn, all = known.turn, {}
  for _, page in ipairs(tl.pageNames(known)) do
    for _, o in ipairs(known.pages[page] or {}) do all[#all + 1] = o end
  end
  if known.turn == turn then known.all = all end
  return all
end

-- The task a task page is for, of `list`, those on it by place: the first that is no
-- subtask. With the state Throughline just wrote, then it is a copy.
function tl.ownTask(list)
  for _, t in ipairs(list) do
    if not t.parent then
      if not tl.pending[t.page] then return t end
      local state = pendingState(t.page, t.state)
      if state == t.state then return t end
      local copy = {}
      for k, v in pairs(t) do copy[k] = v end
      -- the index's `done` for the [x] that is no longer there
      if t.done == true and tl.isClosedState(t.state) then copy.done = false end
      copy.state = state
      return copy
    end
  end
end

-- Forget what Throughline wrote where the pages say something else by now.
function tl.checkAllPending()
  for page in pairs(tl.pending) do tl.checkPending(page) end
  for page in pairs(tl.pendingDue) do tl.checkPending(page) end
end

-- The source task of every task page, optionally only those linking to
-- `project`, with states just written by Throughline already applied.
function tl.sources(project)
  tl.checkAllPending()
  local folder, known, out = tl.taskFolder(), tl.indexed("task"), {}
  for _, page in ipairs(tl.pageNames(known)) do
    if string.sub(page, 1, #folder) == folder and not tl.deleting[page] then
      local t = tl.ownTask(known.pages[page] or {})
      if t and (not project or contains(t.links, project)) then out[#out + 1] = t end
    end
  end
  return out
end

--[==[ outdent for the lines of a task that gets a page. A line of dashes for a table
-- that is only text, as it is indented, stays that way: at the margin it would end
-- the task. ]==]
function tl.outdentLine(line, cols)
  local out = outdent(line, cols)
  return string.find(out, "^|%s*:?%-") and line or out
end

-- What a task line starts with, up to its state: any list marker, as
-- SilverBullet has it. A pattern to put "^" and the indentation before.
local TASK_MARKS = { "[-*+][ \t]+%[[^%[%]]*%]", "%d+[.)][ \t]+%[[^%[%]]*%]" }

-- Whether `line` is a task once the pattern `before` is matched at its start:
-- the last character of its "[state]", or nil. [text](url) is a link.
local function taskMark(line, before)
  if not string.find(line, "[", 1, true) then return nil end
  for _, mark in ipairs(TASK_MARKS) do
    local _, p = string.find(line, "^" .. before .. mark)
    if p and string.sub(line, p + 1, p + 1) ~= "(" then return p end
  end
  return nil
end

-- the state between the brackets of a task line
local function stateIn(line) return string.match(line, "%[([^%[%]]*)%]") end

-- the HTML tags that start a block, which goes on until a blank line
local HTML_BLOCKS = { "div", "details", "summary", "section", "table", "ul", "ol", "li", "p", "form",
  "center", "blockquote", "aside", "article", "header", "footer", "main", "nav", "fieldset", "figure",
  "h1", "h2", "h3", "h4", "h5", "h6", "hr", "iframe", "dl", "tr", "td", "th", "tbody", "thead" }

-- the ``` or ~~~ that opens a code block on a line without its indentation
function tl.fenceIn(rest)
  if not string.find(rest, "^[`~]") then return nil end
  return string.match(rest, "^(```+)[^`]*$") or string.match(rest, "^(~~~+)")
end

--[==[ Reads Markdown line by line, by Markdown's own rules. `items` are the list items
-- the last line is in: { col = from which column text is theirs, numbered }.
-- read(line, ls, i) says what `line` is: "blank"; "on" when it goes on the block
-- above it, at any indentation; "code"; or "block" when it starts one. After "on"
-- and "block" also in how many items it is, and after "block" the line without its
-- indentation. With `ls`, the lines `line` is the `i`th of, it knows tables and
-- comments too. ]==]
function tl.lineReader()
  local r = { items = {}, para = false } -- para: the line above is text that the next may go on
  local items, fence, html, pipe, blank = r.items, nil, nil, false, false
  local lastClose = nil -- the last line with the end of a comment, once needed
  function r.read(line, ls, i)
    -- the two most common kinds of line first, only for speed: text on text, and an
    -- item with a bullet and text
    if not html and not fence then
      if r.para and string.find(line, "^[ \t]*%a") and (pipe or not string.find(line, "|", 1, true)) then
        return "on", #items
      end
      local lead, space = string.match(line, "^( *)[-*+]( +)[%a%[]")
      if lead and #space <= 4 then
        local at = 0
        while items[at + 1] and #lead >= items[at + 1].col do at = at + 1 end
        if #lead - (at > 0 and items[at].col or 0) < 4 then
          while #items > at do table.remove(items) end
          table.insert(items, { col = #lead + 1 + #space, numbered = false })
          r.para, blank = true, false
          pipe = string.find(line, "|", 1, true) ~= nil and string.find(string.gsub(line, "\\.", ""), "|", 1, true) ~= nil
          return "block", at, string.sub(line, #lead + 1)
        end
      end
    end
    local below = ls and (ls[i + 1] or "")
    if string.sub(line, -1) == "\r" then line = string.sub(line, 1, -2) end
    local indent = indentOf(line)
    -- how many of the items this line is indented into
    local depth = 0
    while items[depth + 1] and indent >= items[depth + 1].col do depth = depth + 1 end
    local extra = indent - (depth > 0 and items[depth].col or 0)
    local afterBlank = blank
    blank = not string.find(line, "%S")
    if blank then
      -- a blank line ends text and HTML, but not a comment
      r.para = false
      if html and not html.comment then html = nil end
      return "blank"
    end
    if html and not (html.comment and afterBlank and depth < html.depth) then
      if html.comment and string.find(line, "-->", 1, true) then html = nil end
      return "on", #items
    end
    html = nil
    -- an item that ends takes its open code block with it
    if fence and depth < fence.depth then fence = nil end
    local rest = string.sub(line, #string.match(line, "^[ \t]*") + 1)
    -- its first character: this runs for every line of a page, so it looks for each
    -- thing only where it can be
    local c = string.sub(rest, 1, 1)
    local tick = extra < 4 and tl.fenceIn(rest)
    if fence then
      if tick and string.sub(tick, 1, 1) == string.sub(fence.tick, 1, 1) and #tick >= #fence.tick
        and string.find(line, "^%s*[`~]+%s*$") then fence = nil end
      return "code"
    end
    if extra >= 4 then
      -- goes on the text above, or is code
      if r.para then return "on", #items end
      while #items > depth do table.remove(items) end
      return "code"
    end
    local numbered = not r.para
    if not numbered and string.find(c, "%d") then
      for _, it in ipairs(items) do numbered = numbered or it.numbered end
    end
    local tag = c == "<" and (string.match(rest, "^</?(%a[%w]*)[%s/>]") or string.match(rest, "^</?(%a[%w]*)$")) or nil
    local htmlTag = tag ~= nil and contains(HTML_BLOCKS, string.lower(tag))
    local comment = below ~= nil and startsWith(rest, "<!--")
    local starts = startsBlock(line, numbered) or htmlTag or comment
    if below and not starts then
      starts = string.find(rest, "^[-*+#]$") ~= nil or not pipe and tl.startsTable(line, below)
    end
    if not starts and r.para then
      -- text at any indentation goes on the text above, in its item
      if string.find(line, "^%s*=+%s*$") and (not below or depth == #items) then r.para = false end
      return "on", #items
    end
    while #items > depth do table.remove(items) end
    local whole = rest
    -- the item, and those that start on the same line: "- - text"
    local col = indent
    local mark = string.find(rest, "^[-*+%d]") and not isRule(rest) and itemMark(rest .. " ")
    while mark do
      local gap = tl.markGap(mark, col)
      rest = string.sub(rest, #mark + 1)
      local wide = #string.match(mark, "^%S+")
      col = col + wide + ((gap > 4 or rest == "") and 1 or gap)
      table.insert(items, { col = col, numbered = string.find(mark, "^%d") ~= nil })
      if gap > 4 then rest = ""; break end
      mark = string.find(rest, "^[-*+%d]") and not isRule(rest) and itemMark(rest .. " ")
    end
    tick = tl.fenceIn(rest)
    if tick then fence = { tick = tick, depth = #items } end
    if htmlTag then html = { depth = #items } end
    if comment and not string.find(rest, "-->", 1, true) then
      if not lastClose then
        lastClose = #ls
        while lastClose > 0 and not string.find(ls[lastClose], "-->", 1, true) do lastClose = lastClose - 1 end
      end
      -- one that is never closed hides nothing
      if lastClose > i then html = { comment = true, depth = #items } end
    end
    -- text in a quote goes on over lines without the ">" as well
    local quoted = string.sub(rest, 1, 1) == ">" and string.gsub(rest, "^>[%s>]*", "") or rest
    r.para = quoted ~= "" and not tick and not comment
      and (not string.find(quoted, "^[-*_#]") or not isRule(quoted) and not string.find(quoted .. (ls and " " or ""), "^#+ "))
    -- a | in the first line, also that of a link, and SilverBullet starts no table
    -- in the text after it
    pipe = string.find(rest, "|", 1, true) ~= nil and string.find(string.gsub(rest, "\\.", ""), "|", 1, true) ~= nil
    return "block", depth, whole
  end
  return r
end

-- What tl.lineReader says of each of `ls`, the lines of a page: the kinds, and in
-- how many items each is. With `upto`, only up to that line.
function tl.readLines(ls, upto)
  local kinds, depths, first = {}, {}, 1
  if ls[1] and string.find(ls[1], "^%-%-%-\r?$") then -- frontmatter
    for i = 2, #ls do
      if string.find(ls[i], "^%-%-%-%s*$") then first = i + 1; break end
    end
  end
  local reader = tl.lineReader()
  for i = 1, upto or #ls do
    if i < first then kinds[i] = "code" else kinds[i], depths[i] = reader.read(ls[i], ls, i) end
  end
  return kinds, depths
end

--[==[ The last line of the task that starts at line `at` of `ls`, for giving it a page:
-- with everything indented deeper, also after blank lines, and the lines at any
-- indentation that its text or that of an item in it goes on over (`kinds`, from
-- tl.readLines). itemEnd, for lists of projections, does not have those after a
-- nested item. ]==]
function tl.taskItemEnd(ls, at, kinds)
  local indent, last = indentOf(ls[at]), at
  for i = at + 1, #ls do
    if kinds[i] ~= "blank" then
      if kinds[i] ~= "on" and indentOf(ls[i]) <= indent then break end
      last = i
    end
  end
  return last
end

--[==[ The last line of the text of the task on line `at` of `ls`: its first paragraph,
-- with the indented lines a wrapped one goes on over. A link or an attribute added
-- to the task goes at the end of that line, not in the middle of a sentence. A line
-- that is not indented deeper than the task may well be a note, so it is left out.
-- In a > quote the lines are read without their ">". `kinds` are tl.readLines of `ls`. ]==]
function tl.textEnd(ls, at, kinds)
  if string.find(ls[at], "^[ \t]*>") then
    local function inside(l)
      local deep = 0
      while true do
        local rest = string.match(l, "^[ \t]*> ?(.*)$")
        if not rest then return l, deep end
        l, deep = rest, deep + 1
      end
    end
    local first, level = inside(ls[at])
    local sub = { first }
    for i = at + 1, #ls do
      local l, deep = inside(ls[i])
      if deep ~= level then break end
      table.insert(sub, l)
    end
    return at + tl.textEnd(sub, 1) - 1
  end
  local last, indent = at, indentOf(ls[at])
  local function goesOn(l) return l and string.find(l, "%S") and indentOf(l) > indent end
  if not goesOn(ls[at + 1]) then return last end -- most tasks
  kinds = kinds or tl.readLines(ls)
  local numbered = inNumbered(ls, at)
  -- nothing goes on a line of =, which makes the text a heading, nor on a table's
  while goesOn(ls[last + 1]) and kinds[last + 1] == "on" and not startsBlock(ls[last + 1], numbered)
    and not string.find(ls[last + 1], "^%s*[=|]") do
    last = last + 1
  end
  return last
end

-- the last character of that text, for the task whose line has character `s` of `text`
function tl.textEndAt(text, s)
  local ls = splitLines(text)
  local last = tl.textEnd(ls, tl.lineAt(text, s))
  local e = tl.lineStarts(ls)[last] + #ls[last] - 1
  return string.sub(text, e, e) == "\r" and e - 1 or e
end

-- the first `n` of `lines`, a task's text, as one string for its title; a "\" that
-- breaks a line is not part of it
function tl.joinText(lines, n)
  local out = lines[1]
  for i = 2, n do
    if string.sub(out, -1) == "\\" then out = string.sub(out, 1, -2) end
    out = out .. "\n" .. lines[i]
  end
  return out
end

-- Whether `line` is the head of a table, by the line of dashes `below` it. In the
-- middle of text SilverBullet takes no indented | for the start of those.
function tl.startsTable(line, below)
  if not string.find(line, "|", 1, true) or not string.find(below, "^|?%s*:?%-+:?%s*|[|%s:%-]*$") then return false end
  local function cells(l)
    l = string.gsub(trim(string.gsub(l, "\\|", "")), "^|", "")
    local _, n = string.gsub(string.gsub(l, "|$", ""), "|", "")
    return n
  end
  return cells(line) == cells(below)
end

--[==[ Where the task page's task line is in `text`: its first character (the
-- list marker) and last, or nil when the page has no top-level task. Tasks
-- in frontmatter, in code, in HTML and under a list item do not count, as
-- they do not for the index. A CRLF line end is not part of the line. ]==]
local function taskLineIn(text)
  local pos, reader = 1, tl.lineReader()
  local _, fm = string.find(text, "^%-%-%-\r?\n.-\n%-%-%-[ \t]*\r?\n")
  if string.find(text, "^%-%-%-\r?\n%-%-%-") then fm = nil end
  if fm then pos = fm + 1 end
  while pos <= #text do
    local nl = string.find(text, "\n", pos, true) or (#text + 1)
    local e = nl - 1
    if string.sub(text, e, e) == "\r" then e = e - 1 end
    local line = string.sub(text, pos, e)
    local kind, depth, rest = reader.read(line)
    if kind == "block" and depth == 0 and not isRule(line) then
      local p = taskMark(rest, "")
      -- five spaces after the marker make it code
      if p and indentOf(string.match(rest, "^%S+(%s*)")) < 5 then return pos + #line - #rest, e end
    end
    pos = nl + 1
  end
  return nil
end

--[==[ The last character of the task that starts at `s` and whose first line ends
-- at `e`: a task runs over the lines after it until a blank line or another
-- block, and attributes there are the task's as well. ]==]
local function taskEndIn(text, s, e)
  local numbered
  while true do
    local _, nl = string.find(text, "^\r?\n", e + 1)
    if not nl or nl >= #text then return e end
    local stop = (string.find(text, "\n", nl + 1, true) or (#text + 1)) - 1
    if string.sub(text, stop, stop) == "\r" then stop = stop - 1 end
    local line = string.sub(text, nl + 1, stop)
    if numbered == nil and isNumbered(line) then
      -- only now, as it reads the page from the top
      local ls = splitLines((string.gsub(string.sub(text, 1, e), "\r\n", "\n")))
      local _, below = string.gsub(string.sub(text, s, e), "\n", "")
      numbered = inNumbered(ls, #ls - below)
    end
    if startsBlock(line, numbered) then return e end
    e = stop
  end
end

-- Page text `text` read once, for the functions that ask about its tasks: its lines
-- `ls`, where they start, and their kinds and depths (tl.readLines).
function tl.readPage(text)
  local ls = splitLines(text)
  local kinds, depths = tl.readLines(ls)
  return { text = text, ls = ls, starts = tl.lineStarts(ls), kinds = kinds, depths = depths, own = {} }
end

-- tl.wordsOf the text of `pg`, from tl.readPage
function tl.pageWords(pg)
  if not pg.words then pg.words = tl.wordsOf(pg.text) end
  return pg.words
end

-- inNumbered for line `i` of `pg`, from one look at all lines
function tl.numberedAt(pg, i)
  if not pg.numbered then
    pg.numbered = {}
    local above = {} -- the items the line can be nested in: { indent, numbered }
    for j, l in ipairs(pg.ls) do
      local numbered, indent = isNumbered(l), indentOf(l)
      local item = itemMark(l)
      if not item and string.find(l, "^%S") and not string.find(pg.ls[j - 1] or "", "%S") then above = {} end
      local k = #above
      while k > 0 and above[k].indent >= indent do k = k - 1 end
      numbered = numbered or k > 0 and above[k].numbered
      pg.numbered[j] = numbered
      if item then
        while #above > k do table.remove(above) end
        table.insert(above, { indent = indent, numbered = numbered })
      end
    end
  end
  return pg.numbered[i]
end

--[==[ The words (tl.wordsOf) of the task on line `i` of `pg`: on that line and those its
-- text goes on over (as taskEndIn), no further than its item goes, so all of it is on
-- the page the task gets. ]==]
function tl.ownWords(pg, i)
  if pg.own[i] then return pg.own[i] end
  local ls, last = pg.ls, i
  local stop = tl.taskItemEnd(ls, i, pg.kinds)
  while last < stop do
    local l = ls[last + 1]
    -- the page is only looked at for a number other than 1
    if startsBlock(l, true) and (startsBlock(l, false) or tl.numberedAt(pg, i)) then break end
    last = last + 1
  end
  local e = pg.starts[last + 1] - 2
  if string.sub(pg.text, e, e) == "\r" then e = e - 1 end
  pg.own[i] = string.sub(tl.pageWords(pg), pg.starts[i], e)
  return pg.own[i]
end

-- the number of the line that character `s` of `text` is on
function tl.lineAt(text, s)
  local _, n = string.gsub(string.sub(text, 1, s - 1), "\n", "")
  return n + 1
end

-- the project that the task of task page `pg` names itself
function tl.projectOfTask(pg)
  local s = taskLineIn(pg.text)
  return s and projectIn(tl.ownWords(pg, tl.lineAt(pg.text, s))) or nil
end

--[==[ The project of task page `pg`, for a task at `at` (0-based) on it that is to get a
-- page: that of the page's task, else one in the notes. No notes are the other tasks
-- on the page, each with all that is under it. ]==]
function tl.projectOfPage(pg, at)
  local own = tl.projectOfTask(pg)
  if own then return own end
  local ls, starts, ws, notes, i = pg.ls, pg.starts, splitLines(tl.pageWords(pg)), {}, 1
  while i <= #ls do
    local last = taskMark(ws[i], "[%s>]*") and tl.taskItemEnd(ls, i, pg.kinds)
    if last and (at < starts[i] - 1 or at >= starts[last + 1] - 1) then
      i = last + 1
    else
      table.insert(notes, ws[i])
      i = i + 1
    end
  end
  return projectIn(table.concat(notes, "\n"))
end

--[==[ Whether what follows line `last` of `pg` would become text of list item `line`, put
-- in place of the lines `at` to `last`: a table at the margin, or text after a
-- heading or code that ended the task's text. It takes a blank line between them. ]==]
function tl.needsBlank(pg, at, last, line)
  local below = pg.ls[last + 1]
  if not below or pg.kinds[last + 1] == "blank" then return false end
  if pg.kinds[last + 1] == "block" and startsBlock(below, false) then return false end -- most of the time
  local ls = {}
  for i = 1, at - 1 do ls[i] = pg.ls[i] end
  table.insert(ls, line)
  for i = last + 1, #pg.ls do table.insert(ls, pg.ls[i]) end
  local kinds = tl.readLines(ls, at + 1)
  return kinds[at + 1] == "on"
end

-- an attribute value as the index has it: without the quotes around it
local function unquote(v)
  return string.match(v, "^\"(.*)\"$") or string.match(v, "^'(.*)'$") or v
end

--[==[ The page a link-valued attribute points to. In the page text it is
-- "[[Tasks/x|alias]]"; the index hands it back in its own wrapping, so take
-- a page field from a table, else the first link in the text, else the text
-- without brackets, braces, quotes and the alias. ]==]
local function linkTarget(v)
  if v == nil then return nil end
  if type(v) == "table" then v = v.page or v.toPage or v.ref or v.name or v[1] end
  if v == nil then return nil end
  v = tostring(v)
  local link = string.match(v, "%[%[([^%]|]+)")
  if link then return trim(link) end
  v = string.gsub(v, "|.*$", "")
  v = trim(unquote(trim((string.gsub(v, "[%[%]{}]", "")))))
  return v ~= "" and v or nil
end

--[==[ The attributes of a task page's task, read from the page text, so they are
-- current even before the index catches up:
-- { due = "2026-11-01", blockedBy = "Tasks/x" }. A link value gives the page.
-- Of an attribute written twice the last one counts, as for the index. ]==]
function tl.taskAttrs(page)
  local text = tl.read(page) or ""
  local s, e = taskLineIn(text)
  local attrs = {}
  if not s then return attrs end
  for _, a in ipairs(attrsIn(string.sub(text, s, taskEndIn(text, s, e)))) do
    local link, read = string.match(a.value, "^[%[\"' ]*%[%[([^%]|]+)"), tl.attrReaders[a.key]
    -- [due: [[1], [2]]] is no link: kept whole, to say what is written
    attrs[a.key] = link and (not read or read(link)) and link or unquote(a.value)
  end
  return attrs
end

-- The state of the task on a task page with text `text`, and its due date: what
-- is written when that is no date, false without one. nil when it has no task.
function tl.stateAndDue(text)
  local s, e = taskLineIn(text)
  if not s then return nil end
  local due = false
  for _, a in ipairs(attrsIn(string.sub(text, s, taskEndIn(text, s, e)))) do
    if a.key == "due" then due = unquote(a.value) end
  end
  return stateIn(string.sub(text, s, e)), tl.dateOf(due) or due ~= "" and due
end

-- remember a due date just written, until the index has it
local function noteDue(page, value)
  local due = tl.dateOf(value) or tl.option(value) or false
  tl.pendingDue[page] = { due = due, at = clock() }
  if tl.dueMap then tl.dueMap[page] = due end
end

-- The chip of a task that repeats: "Weekly", or what is written when that is no
-- interval. Nil for any other task.
function tl.repeatChip(t)
  local v = t["repeat"]
  if v == nil or v == "" then return nil end
  local iv = tl.intervalOf(v)
  if not iv then return tl.oddChip("tl-repeat", "repeat", tl.textOf(v)) end
  return { cssClass = "tl-chip tl-repeat", title = "Repeats: finishing it opens it again for the next date", text = tl.intervalLabel(iv) }
end

-- The day a task (from cleanAttrs) was finished or cancelled, or nil: a `done:` date
-- written by hand counts when Throughline wrote none.
function tl.closedOn(t)
  if tl.taskCategory(t) == "cancelled" then return t.cancelled end
  return t.completed or tl.dateOf(t.done)
end

-- The last character of the task that starts at character `s` of `text`: of its text
-- and of the lines after it that can hold its attributes.
function tl.taskSpanEnd(text, s)
  local e = (string.find(text, "\n", s, true) or (#text + 1)) - 1
  if string.sub(text, e, e) == "\r" then e = e - 1 end
  return math.max(tl.textEndAt(text, s), taskEndIn(text, s, e))
end

-- What is written for attribute `key` of that task, the last one if there are several;
-- false without one.
function tl.attrAt(text, s, key)
  local value = false
  for _, a in ipairs(attrsIn(string.sub(text, s, tl.taskSpanEnd(text, s)))) do
    if a.key == key then value = a.value end
  end
  return value
end

--[==[ `text` with attribute `key` of that task set to `value`, in its place or at the end
-- of the task's text, or taken out when `value` is false. Only the one space that
-- Throughline puts before an attribute goes with it. ]==]
function tl.putAttr(text, s, key, value)
  local e = tl.taskSpanEnd(text, s)
  local new, found = string.sub(text, s, e), {}
  for _, a in ipairs(attrsIn(new)) do
    if a.key == key then table.insert(found, a) end
  end
  local last = found[#found]
  if value then
    local piece = "[" .. key .. ": " .. value .. "]"
    if last then
      new = string.sub(new, 1, last.from - 1) .. piece .. string.sub(new, last.to + 1)
      table.remove(found)
    else
      local at = tl.textEndAt(text, s) - s + 1
      new = string.sub(new, 1, at) .. " " .. piece .. string.sub(new, at + 1)
    end
  end
  for i = #found, 1, -1 do
    local a = found[i]
    local before = string.match(string.sub(new, 1, a.from - 1), "[^\n]*$")
    if string.find(before, "%S") and string.sub(before, -1) == " " then
      new = string.sub(new, 1, a.from - 2) .. string.sub(new, a.to + 1)
    else
      new = cutOut(new, a.from, a.to)
    end
  end
  return string.sub(text, 1, s - 1) .. new .. string.sub(text, e + 1)
end

-- Whether an attribute's written value `v` is a date and nothing else, as Throughline
-- writes `completed` and `cancelled`.
function tl.isDay(v) return v ~= false and v ~= nil and string.match(v, "^%d%d%d%d%-%d%d%-%d%d$") ~= nil end

--[==[ How often a task repeats, from its [repeat: ...]: daily, weekly, monthly or yearly,
-- or a number of days, weeks, months or years, as 3d, 2w, 6m, 1y. Returns { n =, unit = },
-- or nil when `v` is no interval. ]==]
tl.intervalWords = { daily = "1d", weekly = "1w", monthly = "1m", yearly = "1y" }
function tl.intervalOf(v)
  local s = string.lower(trim(tl.textOf(v) or ""))
  local n, unit = string.match(tl.intervalWords[s] or s, "^(%d+)%s*([dwmy])$")
  n = tonumber(n)
  return n and n >= 1 and n <= 999 and { n = n, unit = unit } or nil
end

-- "Weekly", "Every 2 weeks"
function tl.intervalLabel(iv)
  local words = { d = { "Daily", "days" }, w = { "Weekly", "weeks" }, m = { "Monthly", "months" }, y = { "Yearly", "years" } }
  local w = words[iv.unit]
  return iv.n == 1 and w[1] or "Every " .. iv.n .. " " .. w[2]
end

--[==[ The first date after both `base` and `now` that is a whole number of intervals `iv`
-- after `base`, on `day` of the month when that is given. In a month without that day it is
-- the month's last one. ]==]
function tl.nextDate(base, iv, now, day)
  local from, today = dayNumber(base), dayNumber(now)
  if iv.unit == "d" or iv.unit == "w" then
    local step = iv.unit == "w" and iv.n * 7 or iv.n
    return isoOf(from + step * math.max(1, math.floor((today - from) / step) + 1))
  end
  local function month(iso) return tonumber(string.sub(iso, 1, 4)) * 12 + tonumber(string.sub(iso, 6, 7)) - 1 end
  local function first(m) return dayNumber(string.format("%04d-%02d-01", math.floor(m / 12), m % 12 + 1)) end
  local step = iv.unit == "y" and iv.n * 12 or iv.n
  day = day or tonumber(string.sub(base, 9, 10))
  local at = month(base) + step * math.max(1, math.floor((month(now) - month(base)) / step))
  while true do
    local n = math.min(first(at) + day - 1, first(at + 1) - 1)
    if n > today then return isoOf(n) end
    at = at + step
  end
end

--[==[ Finishing a task that repeats opens it again for the next time, all in one edit: the
-- first planned state, `due` and `scheduled` moved on by the same number of days, to
-- after today (with neither, `due` is added), [lastCompleted: <today>], no progress,
-- and the finished subtasks under it open again. The dates keep what is written with
-- them, such as a time, and one that cannot be read stays as it is. When the next month
-- has no such day, [repeatDay: <day>] keeps it for the one after. Returns the edit, as tl.stateEdit, with `repeated`, the
-- `state` it has now, `next` (the message's date) and its `due` as written, before
-- (`dueWas`) and after; or nil when the task does not repeat. ]==]
function tl.repeatEdit(text, s, iv)
  local state = " "
  for _, st in ipairs(tl.states()) do
    if tl.categoryOf(st.state) == "planned" then state = st.state; break end
  end
  local new = text
  local function open(at)
    local from = string.find(new, "[", at, true)
    local to = string.find(new, "]", from, true)
    new = string.sub(new, 1, from) .. state .. string.sub(new, to)
    for _, key in ipairs({ "completed", "cancelled" }) do
      if tl.isDay(tl.attrAt(new, at, key)) then new = tl.putAttr(new, at, key, false) end
    end
  end
  -- from the last subtask up, so that those above stay where they are
  local pg, line = tl.readPage(text), tl.lineAt(text, s)
  local stop = tl.taskItemEnd(pg.ls, line, pg.kinds)
  for i = stop, line + 1, -1 do
    local l = pg.ls[i]
    if pg.kinds[i] == "block" and taskMark(l, "[ \t]*") and tl.categoryOf(stateIn(l)) == "done" then
      open(pg.starts[i] + #string.match(l, "^[ \t]*"))
    end
  end
  open(s)
  local now, dates, base = today(), {}, nil
  for _, key in ipairs({ "due", "scheduled" }) do
    local raw = tl.attrAt(text, s, key)
    local day = raw and tl.dateOf(string.gsub(raw, "[%[%]\"']", ""))
    if day then dates[key] = { raw = raw, day = day }; base = base or day end
  end
  -- the 31st, when the last time was the last day of a shorter month
  local from = base or now
  local day, kept = tonumber(string.sub(from, 9, 10)), tonumber(unquote(tl.attrAt(text, s, "repeatDay") or ""))
  local monthly = iv.unit == "m" or iv.unit == "y"
  if monthly and kept and kept > day and kept <= 31 and string.sub(addDays(from, 1), 9, 10) == "01" then day = kept end
  local moved = tl.nextDate(from, iv, now, day)
  local by = dayNumber(moved) - dayNumber(from)
  local due = tl.attrAt(text, s, "due")
  local edit = { repeated = true, state = state, dueWas = due, due = due }
  for _, key in ipairs({ "due", "scheduled" }) do
    local d = dates[key]
    local value = d and string.gsub(d.raw, "%d%d%d%d%-%d%d?%-%d%d?", addDays(d.day, by), 1)
      -- nothing else is written there; what cannot be read stays
      or not base and key == "due" and unquote(due or "") == "" and unquote(tl.attrAt(text, s, "scheduled") or "") == "" and moved
    if value then
      new = tl.putAttr(new, s, key, value)
      if key == "due" then edit.due = value end
      edit.next = edit.next or "Next " .. key .. " " .. shortDate(d and addDays(d.day, by) or moved)
    end
  end
  if monthly and edit.next and tonumber(string.sub(moved, 9, 10)) < day then
    new = tl.putAttr(new, s, "repeatDay", tostring(day))
  elseif kept then
    new = tl.putAttr(new, s, "repeatDay", false)
  end
  new = tl.putAttr(new, s, "lastCompleted", now)
  if tonumber(unquote(tl.attrAt(new, s, "progress") or "")) then new = tl.putAttr(new, s, "progress", false) end
  local e = pg.starts[stop + 1] - 2
  if string.sub(text, e, e) == "\r" then e = e - 1 end
  e = math.max(e, tl.taskSpanEnd(text, s))
  edit.was, edit.now = string.sub(text, s, e), string.sub(new, s, #new - (#text - e))
  return edit
end

--[==[ What giving the task that starts at character `s` of `text` the state `state` writes
-- besides that state: [completed: <today>] when it is finished, [cancelled: <today>]
-- when it is cancelled, neither when it is open again. Between two states of one
-- category the date stays, and a `done:` date written by hand is one already.
-- `dates`, { completed =, cancelled = } as written or false, says what to write
-- instead. Returns { was =, now =, the task's text before and after, dates = what it
-- had }, or nil when the task stays open or stays closed in the same way. An open task
-- that repeats and is finished gets tl.repeatEdit instead; when its interval cannot be
-- read it is closed, and that is in the edit's `unread`. ]==]
function tl.stateEdit(text, s, state, dates)
  local open = string.find(text, "[", s, true)
  local old = stateIn(string.sub(text, open))
  local function kind(st) return tl.isClosedState(st) and tl.categoryOf(st) or "open" end
  local to = kind(state)
  if not dates and kind(old) == to then return nil end
  local unread
  if not dates and to == "done" and kind(old) == "open" then
    local raw = tl.attrAt(text, s, "repeat")
    local every = raw and unquote(raw)
    local iv = every and tl.intervalOf(every)
    if iv then return tl.repeatEdit(text, s, iv) end
    unread = every ~= "" and every or nil
  end
  local had = { completed = tl.attrAt(text, s, "completed"), cancelled = tl.attrAt(text, s, "cancelled") }
  if not dates then
    -- what is written there and is no bare date, such as a reason, is not Throughline's
    dates = {}
    for key, v in pairs(had) do dates[key] = v and v ~= "" and not tl.isDay(v) and v or false end
    if to == "cancelled" then
      dates.cancelled = dates.cancelled or today()
    elseif to == "done" and not tl.dateOf(unquote(tl.attrAt(text, s, "done") or "")) then
      dates.completed = dates.completed or today()
    end
  end
  local new = string.sub(text, 1, open) .. state .. string.sub(text, open + #old + 1)
  for _, key in ipairs({ "completed", "cancelled" }) do
    if dates[key] ~= had[key] then new = tl.putAttr(new, s, key, dates[key]) end
  end
  local e = tl.taskSpanEnd(text, s)
  return { was = string.sub(text, s, e), now = string.sub(new, s, #new - (#text - e)), dates = had, unread = unread }
end

-- `text` with edit `undo` (from tl.stateEdit) of the task at character `s` taken back,
-- or nil when that task no longer is what the edit wrote.
function tl.takeBack(text, s, undo)
  local e = s + #undo.now
  if string.sub(text, s, e - 1) ~= undo.now or not (e > #text or string.find(text, "^\r?\n", e)) then return nil end
  return string.sub(text, 1, s - 1) .. undo.was .. string.sub(text, e)
end

--[==[ Set the state of a task page's task: the first task line on the page.
-- Returns the state it had, or nil and why nothing was written. With
-- `expect`, it writes only while the task is still in that state (an Undo).
-- When it wrote more than the state (tl.stateEdit) that edit is the second result;
-- an Undo gives it as `undo`, to get the task's text back as it was, or when that was
-- edited since, its state and dates. A task that repeats is then left as it is. ]==]
function tl.setTaskPageState(page, state, expect, undo)
  local old, why = attempt(page, function()
    local text = tl.read(page)
    local s, e = taskLineIn(text)
    if not s then return nil, "No task found on " .. page end
    local cur = stateIn(string.sub(text, s, e))
    if expect and cur ~= expect then return nil, page .. " has changed since. Nothing was changed." end
    local back = undo and tl.takeBack(text, s, undo)
    if back then
      tl.write(page, back)
      return cur
    end
    if undo and undo.repeated then return nil, page .. " has changed since. Nothing was changed." end
    return cur, cur ~= state and writeState(page, s - 1, cur, state, text, undo and undo.dates) or nil
  end)
  if old then
    local rep = why and why.repeated and why
    tl.noteState(page, rep and rep.state or state)
    if rep then noteDue(page, unquote(rep.due or "")) end
    if undo and undo.repeated then noteDue(page, unquote(undo.dueWas or "")) end
  end
  return old, why
end

--[==[ Set attribute `key` on a task page's task to `value`, writing
-- `[key: value]` at the end of the task's text, or replacing the one there.
-- An empty or nil value removes the attribute. Returns the value it had
-- (as written, a link whole: "[[Tasks/b|B]]"; false when it had none) and
-- { was =, now = }, the task's text before and after, for tl.undoAttr; or nil
-- and why nothing was written. With `expect` (a value, or false for none), it
-- writes only while the attribute still has that value (an Undo).
-- Written twice, the last one counts for the index: that one is replaced and
-- the others go. `also`, { key, value }, is written with it when the task has no date;
-- then it is in the second result as well.
--
-- Not object.update: it writes a date as [due: "2026-12-31"], a link as an
-- escaped string that is no longer a link, and collapses double spaces in
-- the rest of the task's text. ]==]
function tl.setTaskAttr(page, key, value, expect, also)
  local old, why = attempt(page, function()
    local text = tl.read(page)
    local s, first = taskLineIn(text)
    if not s then return nil, "No task found on " .. page end
    local e = taskEndIn(text, s, first)
    local was = string.sub(text, s, e)
    local found = {}
    for _, a in ipairs(attrsIn(was)) do
      if a.key == key then table.insert(found, a) end
    end
    local last = found[#found]
    local cur = last and last.value or false
    if expect ~= nil and cur ~= expect then return nil, page .. " has changed since. Nothing was changed." end
    local set = value ~= nil and tostring(value) ~= ""
    if not last and not set then return cur end
    local new = was
    local piece = "[" .. key .. ": " .. tostring(value) .. "]"
    if last and set then
      new = string.sub(new, 1, last.from - 1) .. piece .. string.sub(new, last.to + 1)
    elseif last then
      new = cutOut(new, last.from, last.to)
    else
      local line = tl.textEndAt(text, s) - s + 1
      new = string.sub(new, 1, line) .. " " .. piece .. string.sub(new, line + 1)
    end
    for i = #found - 1, 1, -1 do new = cutOut(new, found[i].from, found[i].to) end
    local all = string.sub(text, 1, s - 1) .. new .. string.sub(text, e + 1)
    if also and (tl.attrAt(all, s, "due") or tl.attrAt(all, s, "scheduled")) then also = nil end
    if also then
      all = tl.putAttr(all, s, also[1], also[2])
      new = string.sub(all, s, #all - (#text - e))
    end
    tl.write(page, all)
    return cur, { was = was, now = new, also = also }
  end)
  if old ~= nil and key == "due" then noteDue(page, value) end
  if old ~= nil and why and why.also and why.also[1] == "due" then noteDue(page, why.also[2]) end
  return old, why
end

--[==[ -------------------------------------------------------------------------
-- Task details
--
-- Progress, blocked by, and the form that edits a task page's dates,
-- blocker and progress. The projection panel and the expanded board card
-- both use the form.
--------------------------------------------------------------------------- ]==]

--[==[ A task's progress in percent: its `[progress: n]` attribute if it has one,
-- else the share of its subtasks (subtasksByPage) that are done, by their state
-- or a `done:` attribute, cancelled ones left out, else nil. ]==]
local function taskProgress(progressAttr, subs)
  local n = tl.percentOf(progressAttr)
  if n then return n end
  local done, total = 0, 0
  for _, s in ipairs(subs or {}) do
    local cat = tl.taskCategory(s)
    if cat ~= "cancelled" then
      total = total + 1
      if cat == "done" then done = done + 1 end
    end
  end
  if total == 0 then return nil end
  return math.floor(done * 100 / total + 0.5)
end

--[==[ A chip { text =, cssClass =, title = } as an element. The form is
-- SilverBullet's for the chips of a list row, so Focus hands its chips over
-- as they are and the board draws the same ones with this. ]==]
local function chipElement(c)
  return dom.span { class = c.cssClass, title = c.title, dom.span { dom.text(c.text) } }
end

-- The small ring and percentage shown for a task's progress.
local function progressChip(pct)
  return dom.span {
    class = "tl-chip tl-tprog",
    title = pct .. "% done",
    style = "--tl-pct:" .. pct,
    dom.span { class = "tl-ring" },
    pct .. "%",
  }
end

--[==[ The "blocked by <task>" chip for a task whose `blockedBy` names another
-- task page; struck through once that task is finished. The stylesheet draws
-- its icon. ]==]
local function blockedChip(blocker)
  blocker = linkTarget(blocker)
  if not blocker then return nil end
  local done = tl.isFinished(blocker)
  return {
    cssClass = done and "tl-chip tl-blocked tl-unblocked" or "tl-chip tl-blocked",
    title = "Blocked by " .. blocker .. (done and " (finished)" or ""),
    text = tl.titleOf(blocker),
  }
end

--[==[ The form for a task page's dates and progress, used in the projection
-- popover and in an expanded board card. Every field writes as soon as it
-- changes. `attrs` holds the current attribute values (tl.taskAttrs);
-- `subs` the task's subtasks, for progress without a value of its own;
-- `onChange(key, value)` runs after each write.
-- The open tasks other than page `except`, by title, for a "Blocked by" picker:
-- the panel's Choose… and /blocked use the same list. ]==]
local function openTaskRows(except)
  local rows, projects = {}, {}
  for _, p in ipairs(tl.projectList()) do projects[p.name] = true end
  for _, t in ipairs(tl.sources(nil)) do
    if t.page ~= except and not isClosed(t) then
      local project
      for _, l in ipairs(t.links or {}) do
        if projects[l] then project = l; break end
      end
      table.insert(rows, {
        name = tl.titleText(t.name, t.page), description = t.page, page = t.page,
        icon = tl.stateIcon(t.state), project = project,
      })
    end
  end
  table.sort(rows, function(a, b) return a.name < b.name end)
  return rows
end

--[==[ One button per configured state, the current one marked. Used by the task
-- panel and by an open board card, where it is the way to change a state
-- without dragging (touch screens, keyboards). `onPick(state, button)` does
-- the writing and returns true when it worked; only then is the button
-- marked. ]==]
local function stateButtons(current, onPick)
  local buttons = {}
  for _, st in ipairs(tl.states()) do
    local state = st.state
    table.insert(buttons, dom.button {
      class = state == current and "tl-pop-state tl-on" or "tl-pop-state",
      title = st.label,
      ["data-state"] = state,
      onclick = function(e)
        e.preventDefault()
        local b = e.target.closest(".tl-pop-state")
        if onPick(state, b) then tl.markStateButtons(b.closest(".tl-pop-states"), state) end
      end,
      dom.span { class = "tl-icon", ["data-tl-state"] = shownState(state) },
      dom.text(st.label),
    })
  end
  return dom.div { class = "tl-pop-states", role = "group", ["aria-label"] = "State", table.unpack(buttons) }
end

-- Mark `state` as the current one among the state buttons inside `el`.
function tl.markStateButtons(el, state)
  if not el then return end
  local bs = el.querySelectorAll(".tl-pop-state")
  for i = 0, bs.length - 1 do
    local b = bs.item(i)
    if b.getAttribute("data-state") == state then b.classList.add("tl-on") else b.classList.remove("tl-on") end
  end
end

-- What a notification says after an attribute change from the form, on
-- the task titled `title`.
local attrNames = { due = "Due date", scheduled = "Scheduled date", progress = "Progress", blockedBy = "Blocker", ["repeat"] = "Repeat" }
local function attrMessage(title, key, value)
  local name = (attrNames[key] or key) .. " of " .. named(title)
  if value == nil or value == "" then
    if key == "blockedBy" then return named(title) .. " no longer blocked" end
    if key == "repeat" then return named(title) .. " no longer repeats" end
    return name .. " cleared"
  end
  if key == "due" or key == "scheduled" then return name .. " set to " .. shortDate(value) end
  if key == "progress" then return name .. " set to " .. value .. "%" end
  if key == "blockedBy" then return named(title) .. " blocked by " .. named(tl.titleOf(linkTarget(value))) end
  local iv = key == "repeat" and tl.intervalOf(value)
  if iv then return named(title) .. " repeats " .. string.lower(tl.intervalLabel(iv)) end
  return name .. " set to " .. value
end

--[==[ Undo an attribute change: put the task's text back as it was while it is
-- still what the change wrote (`edit`, from tl.setTaskAttr). Edited since,
-- write only `old` back (false: take it out), while the attribute still has
-- `now`, the value the change wrote (false: none). ]==]
function tl.undoAttr(page, key, old, now, edit)
  local back, why
  if edit then
    back, why = attempt(page, function()
      local text = tl.read(page)
      local s, first = taskLineIn(text)
      if not s then return false end
      local e = taskEndIn(text, s, first)
      if string.sub(text, s, e) ~= edit.now then return false end
      tl.write(page, string.sub(text, 1, s - 1) .. edit.was .. string.sub(text, e + 1))
      return true
    end)
    if back and key == "due" then noteDue(page, old and unquote(old) or nil) end
  end
  if back and edit.also then noteDue(page, nil) end
  if back == false or not edit then
    back, why = tl.setTaskAttr(page, key, old or nil, now)
    if back ~= nil and edit and edit.also then tl.setTaskAttr(page, edit.also[1], nil, edit.also[2]) end
  end
  if back == nil then return tl.failed(nil, "Could not undo: " .. why) end
  -- an open panel on this task would show the undone value
  if tl.popoverPage == page then tl.closePopover() end
  tl.refreshCard(page)
  tl.refreshStates()
  return true
end

local function attrForm(page, attrs, subs, onChange)
  --[==[ Write one attribute from control `el`. When the write fails, `revert`
  -- puts the field back and the control says why; when it works on another
  -- page than the open one, a notification offers to undo it. ]==]
  local fills = {} -- the date fields' fill, by key
  local function write(key, value, el, revert, also)
    local old, why = tl.setTaskAttr(page, key, value, nil, also)
    if old == nil then
      if revert then revert() end
      tl.failed(el, why)
      return
    end
    tl.clearFailed(el)
    local now = (value ~= nil and value ~= "") and value or false
    attrs[key] = now and (key == "blockedBy" and linkTarget(now) or now) or nil
    if why and why.also then
      attrs[why.also[1]] = why.also[2]
      fills[why.also[1]](why.also[2])
    end
    if onChange then onChange(key, value) end
    if old ~= now and page ~= editor.getCurrentPage() then
      changed(attrMessage(tl.titleOf(page), key, value), function() return tl.undoAttr(page, key, old, now, why) end)
    end
  end
  -- the page has a value for `key` that control `el` cannot show: say so on it
  local function markOdd(key, el)
    local v = attrs[key]
    if v and v ~= "" and not tl.attrReaders[key](v) then tl.failed(el, tl.oddNote(key, v), true) end
  end
  local function dateRow(key, label)
    local input
    local typing = false
    -- What the field showed when it was last filled: "" also for a value that
    -- is no date, "next week", which stays until a date is chosen.
    local filled
    local function fill(v) input.value = tl.dateOf(v) or ""; filled = input.value end
    fills[key] = fill
    local function revert() fill(attrs[key]) end
    --[==[ Write the field's date. A date being typed changes with every key
    -- (2026-12-02, 2026-12-24, ...) and nothing tells which one is the last, so
    -- typing is written on leaving the field or on Enter; half a date is
    -- dropped then. Until then tl.typingDate is the field, and its board is not
    -- drawn again (tl.board). ]==]
    local function commit()
      if tl.typingDate == input then tl.typingDate = nil end
      local v = input.value or ""
      local whole = v ~= "" and (tonumber(string.sub(v, 1, 4)) or 0) >= 1000
      typing = false
      if (v ~= "" and not whole) or (v == "" and input.validity.badInput) then return revert() end
      if v == filled then return end
      filled = v
      write(key, v, input, revert)
    end
    input = dom.input {
      type = "date",
      class = "tl-date",
      ["data-key"] = key,
      value = tl.dateOf(attrs[key]) or "",
      onkeydown = function(e)
        if e.key == "Enter" then return commit() end
        -- a digit, of any script, or what empties or steps a part of the date
        local digit = string.len(e.key) == 1 and (string.find(e.key, "%d") or string.byte(e.key) > 127)
        if e.ctrlKey or e.metaKey or e.altKey or not (digit
            or contains({ "Backspace", "Delete", "ArrowUp", "ArrowDown", "Unidentified", "Process" }, e.key)) then return end
        typing = true
        tl.typingDate = input
      end,
      -- a date picked from the calendar is whole
      onchange = function() if not typing then commit() end end,
      -- in another window the field keeps the focus: typing can go on after it
      onblur = function()
        if not typing or js.window.document.activeElement ~= input then commit() end
      end,
    }
    filled = input.value
    markOdd(key, input)
    return dom.label {
      class = "tl-attr",
      dom.span { class = "tl-attr-label", label },
      input,
      dom.button {
        class = "tl-attr-clear",
        title = "Clear " .. string.lower(label),
        onclick = function(e)
          e.preventDefault()
          fill("")
          write(key, nil, e.target, revert)
          if not attrs[key] then tl.clearFailed(input) end
        end,
        "×",
      },
    }
  end
  -- Repeat: the usual intervals, and the one the task has when it is another
  local every
  local function showRepeat()
    local v = attrs["repeat"]
    local iv, value = tl.intervalOf(v), ""
    local opts = { dom.option { value = "", dom.text("Does not repeat") } }
    for _, c in ipairs({ "daily", "weekly", "2w", "monthly", "yearly" }) do
      local known = tl.intervalOf(c)
      if iv and iv.n == known.n and iv.unit == known.unit then value = c end
      table.insert(opts, dom.option { value = c, dom.text(tl.intervalLabel(known)) })
    end
    if v and v ~= "" and value == "" then
      value = v
      table.insert(opts, dom.option { value = v, dom.text(iv and tl.intervalLabel(iv) or v) })
    end
    every.replaceChildren(table.unpack(opts))
    every.value = value
    if v and v ~= "" and not iv then tl.failed(every, tl.oddNote("repeat", v), true) end
  end
  every = dom.select {
    class = "tl-date tl-repeat-select", -- looks like the date fields
    ["data-key"] = "repeat",
    onchange = function()
      local v = every.value
      -- it needs a first date to count from
      write("repeat", v ~= "" and v or nil, every, showRepeat, v ~= "" and { "due", today() } or nil)
    end,
  }
  showRepeat()
  local auto = taskProgress(nil, subs)
  local shown, range
  -- Where the slider stands for what the page has, and the label for that. The
  -- browser reports no change for a drag that ends where it began.
  local at, label
  -- the slider and its label for the progress in attrs
  local function showProgress()
    local pct = taskProgress(attrs.progress, subs) or 0
    range.value = tostring(pct)
    at, label = range.value, tl.percentOf(attrs.progress) and (pct .. "%") or (auto and (pct .. "% · subtasks") or "not set")
    shown.textContent = label
  end
  -- the stylesheet keeps room for the longest label, so that the slider does not
  -- change its length under the pointer
  shown = dom.span {
    class = auto and "tl-attr-value tl-attr-auto" or "tl-attr-value",
    ["data-longest"] = auto and "100% · subtasks" or "not set",
  }
  range = dom.input {
    type = "range", min = "0", max = "100", step = "5",
    class = "tl-range",
    ["data-key"] = "progress",
    oninput = function() shown.textContent = range.value == at and label or range.value .. "%" end,
    onchange = function()
      at, label = range.value, range.value .. "%"
      write("progress", at, range, showProgress)
    end,
  }
  showProgress()
  markOdd("progress", range)
  -- Blocked by: another task page, chosen from the open ones
  -- shown as a link to the blocking task; "nothing" when there is none
  local blocker = linkTarget(attrs.blockedBy)
  local blockerName
  local function showBlocker(target, name)
    blocker = target
    blockerName.textContent = target and name or "nothing"
    if target then blockerName.setAttribute("title", name) else blockerName.removeAttribute("title") end
    if target then
      blockerName.setAttribute("href", "/" .. target)
      blockerName.classList.remove("tl-blocker-none")
    else
      blockerName.removeAttribute("href")
      blockerName.classList.add("tl-blocker-none")
    end
  end
  local function revertBlocker()
    local b = attrs.blockedBy
    showBlocker(b, b and tl.titleOf(b))
  end
  blockerName = dom.a {
    class = "tl-attr-value tl-blocker",
    onclick = function(e)
      e.preventDefault()
      if blocker then tl.closePopover(); editor.navigate(blocker) end
    end,
    "nothing",
  }
  showBlocker(blocker, blocker and tl.titleOf(blocker))
  local function chooseBlocker(e)
    e.preventDefault()
    local button = e.target.closest("button")
    local rows = openTaskRows(page)
    -- the picker is outside the panel; keep the panel open while it shows
    tl.picking = true
    local choice = pick("Blocked by which task?", rows)
    -- closing the picker refocuses and scrolls the editor a moment later;
    -- keep the panel open through that too, and the focus in it or in the card
    local function refocus()
      local form = button.isConnected and button.closest(".tl-pop, .tl-card")
      if form and not form.contains(js.window.document.activeElement) then
        button.focus(js.tojs({ preventScroll = true }))
      end
    end
    refocus()
    js.window.setTimeout(function() tl.picking = false; refocus() end, 400)
    if not choice then return end
    showBlocker(choice.page, choice.name)
    write("blockedBy", "[[" .. choice.page .. "]]", button, revertBlocker)
  end
  -- a div, not a label: a click on a label's text would press its first button
  local blockedRow = dom.div {
    class = "tl-attr",
    dom.span { class = "tl-attr-label", "Blocked by" },
    blockerName,
    dom.button { class = "tl-attr-pick", onclick = chooseBlocker, "Choose…" },
    dom.button {
      class = "tl-attr-clear",
      title = "Clear blocked by",
      onclick = function(e)
        e.preventDefault()
        showBlocker(nil)
        write("blockedBy", nil, e.target, revertBlocker)
      end,
      "×",
    },
  }
  return dom.div {
    class = "tl-attrs",
    dateRow("due", "Due"),
    dateRow("scheduled", "Scheduled"),
    dom.label { class = "tl-attr", dom.span { class = "tl-attr-label", "Repeat" }, every },
    blockedRow,
    dom.label {
      class = "tl-attr",
      dom.span { class = "tl-attr-label", "Progress" },
      range,
      shown,
      dom.button {
        class = "tl-attr-clear",
        title = auto and "Use subtasks" or "Clear progress",
        onclick = function(e)
          e.preventDefault()
          range.value = tostring(auto or 0)
          at, label = range.value, auto and (auto .. "% · subtasks") or "not set"
          shown.textContent = label
          write("progress", nil, e.target, showProgress)
          if not attrs.progress then tl.clearFailed(range) end
        end,
        "×",
      },
    },
  }
end

--[==[ -------------------------------------------------------------------------
-- Board
--
-- One column per distinct `column` of the open states, plus a folded Done
-- column. Each card is a <details>: the summary is the card, the body holds
-- subtasks and notes. Card order is the order in which the project page lists
-- its projections; dragging a card rewrites that list.
--------------------------------------------------------------------------- ]==]

-- The chip for a value from t.written that could not be read: the text itself,
-- cut short when long.
function tl.oddChip(cls, key, text)
  local shown = #text > 24 and string.sub(text, 1, 23) .. "…" or text
  return { cssClass = "tl-chip tl-odd " .. cls, title = tl.oddNote(key, text), text = shown }
end

--[==[ The due and scheduled chips of a task (from cleanAttrs), amber when today
-- and, for a due date, red when past, unless the task is finished. A past
-- scheduled date is not late: it only means the task can start. The stylesheet
-- draws a flag before a due date and a calendar before a scheduled one. Shared
-- with the Focus list. ]==]
local function dateChips(t, now)
  local closed = isClosed(t)
  local chips = {}
  local function chip(what)
    local date, written = t[what], t.written and t.written[what]
    if not date then
      if written then table.insert(chips, tl.oddChip("tl-d-" .. what, what, written)) end
      return
    end
    local cls = "tl-chip tl-d-" .. what
    if not closed and what == "due" and date < now then cls = cls .. " tl-overdue"
    elseif not closed and date == now then cls = cls .. " tl-today" end
    local text = date == now and "Today" or shortDate(date)
    table.insert(chips, { cssClass = cls, title = what .. " " .. (written or date), text = text })
  end
  chip("due")
  chip("scheduled")
  return chips
end

-- The chip of a finished or cancelled task: "Done Dec 28". Nil without a date.
function tl.closedChip(t)
  if not isClosed(t) then return nil end
  local key = tl.taskCategory(t) == "cancelled" and "cancelled" or "completed"
  local on, word = tl.closedOn(t), key == "cancelled" and "Cancelled" or "Done"
  if on then return { cssClass = "tl-chip tl-c-" .. key, title = word .. " " .. on, text = word .. " " .. shortDate(on) } end
  local odd = t.written and t.written[key]
  return odd and tl.oddChip("tl-c-" .. key, key, odd) or nil
end

-- the first project the task links to, by folder; used for the card's chip
local function projectOf(t)
  local folder = tl.projectFolder()
  for _, l in ipairs(t.links or {}) do
    if startsWith(l, folder) then return l end
  end
end

-- the page a `partOf` names, also when it links a heading there
function tl.parentIn(v)
  local page = linkTarget(v)
  return page and tl.pageOf(page)
end

--[==[ The pages with a `partOf` of their own, page -> the page it names.
--
-- A widget is drawn again when something it asked the index for changes, and
-- asking for pages would be every save of any page. What an event's listener
-- asks for does not count, so subtasksByPage asks through one. The board misses
-- nothing: a save that changes a task page's partOf, or a page that goes,
-- changes the index of tasks too. ]==]
function tl.partOf()
  local out = {}
  for _, p in ipairs(tl.allOf("partOf")) do
    out[p.name] = tl.parentIn(p.partOf)
  end
  return out
end
event.listen { name = "throughline:partOf", run = function() return tl.partOf() end }

--[==[ Subtasks come from the index, not from the page text: markdown rendered in a
-- widget is attributed to the page it is shown on, so a checkbox drawn from raw
-- text would write into the project page instead of the task page.
--
-- What each task page's progress counts, page -> list: every task nested under
-- its own, however deep, and every task page whose `partOf` names it (a promoted
-- subtask) with all that counts for that page in turn. So promoting a subtask
-- leaves the progress as it was. `sources` is tl.sources(nil), when the caller
-- has it already; it leaves out pages being deleted and has the newest states.
-- With `only`, a list of pages, for those alone. ]==]
local function subtasksByPage(sources, only)
  sources = sources or tl.sources(nil)
  local own, nested = {}, {}
  for _, t in ipairs(sources) do own[t.page] = t end
  local known = tl.indexed("task")
  -- the tasks nested under the own task of `page`
  local function under(page)
    if nested[page] then return nested[page] end
    local out = {}
    -- the range of a task is that of its whole list item: other lists on the
    -- page, with tasks nested in them, are notes
    local t = own[page]
    local to = t and type(t.range) == "table" and tonumber(t.range[2])
    for _, s in ipairs(known.pages[page] or {}) do
      if s.parent and (not to or (s.pos > t.pos and s.pos < to)) then out[#out + 1] = s end
    end
    nested[page] = out
    return out
  end
  -- partOf is on a line of its own, which makes it the page's, or on the task's
  local partOf, promoted = event.dispatch("throughline:partOf")[1] or tl.partOf(), {}
  for _, t in ipairs(sources) do
    local parent = t.partOf and tl.parentIn(t.partOf) or partOf[t.page]
    if parent then
      promoted[parent] = promoted[parent] or {}
      table.insert(promoted[parent], t)
    end
  end
  -- `seen` holds the pages in `list`: a page can be part of itself in the end
  local function collect(page, list, seen)
    seen[page] = true
    for _, s in ipairs(under(page)) do table.insert(list, s) end
    for _, t in ipairs(promoted[page] or {}) do
      if not seen[t.page] then
        table.insert(list, t)
        collect(t.page, list, seen)
      end
    end
  end
  local by = {}
  if not only then
    only = {}
    for page in pairs(known.pages) do
      if not promoted[page] then table.insert(only, page) end
    end
    for page in pairs(promoted) do table.insert(only, page) end
  end
  for _, page in ipairs(only) do
    if not promoted[page] then
      local list = under(page)
      if #list > 0 then by[page] = list end
    else
      local list, seen, all = {}, {}, {}
      collect(page, list, seen)
      -- "- [ ] [[Tasks/x]]", also with a link to its project, beside the page
      -- Tasks/x is the same subtask twice
      for _, s in ipairs(list) do
        local link = s.parent and string.match(s.name, "^%s*%[%[([^%]|#]+)")
        local rest = link and seen[link] and string.gsub(s.name, "%[%[[^%]]*%]%]", "")
        if not rest or string.find(rest, "%S") then table.insert(all, s) end
      end
      by[page] = all
    end
  end
  return by
end

--[==[ The chip naming a card's state when that is not a configured one, as
-- written on the page; nil for any other state. The column the card is in
-- does not tell it, and it has no icon of its own. ]==]
local function unknownChip(state)
  if not isUnknownState(state) then return nil end
  return chipElement({
    cssClass = "tl-chip tl-unknown",
    title = "[" .. state .. "] is not one of the configured states. Drag the card to another column or pick a state to change it.",
    text = string.find(state, "%S") and state or "[" .. state .. "]",
  })
end

--[==[ The chips under a card's title: an unknown state, dates, progress, blocked
-- by. The project is not among them: every card on a board belongs to the
-- board's project. ]==]
local function cardChips(t, now, subs)
  local chips = {}
  local unknown = unknownChip(t.state)
  if unknown then table.insert(chips, unknown) end
  local closed = tl.closedChip(t)
  if closed then table.insert(chips, chipElement(closed)) end
  for _, c in ipairs(dateChips(t, now)) do table.insert(chips, chipElement(c)) end
  local again = tl.repeatChip(t)
  if again then table.insert(chips, chipElement(again)) end
  local pct = taskProgress(t.progress, subs)
  if pct then table.insert(chips, progressChip(pct)) end
  local odd = t.written and t.written.progress
  if odd and not tl.percentOf(odd) then
    local c = tl.oddChip("tl-tprog", "progress", odd)
    c.text = "progress: " .. c.text
    table.insert(chips, chipElement(c))
  end
  local blocked = blockedChip(t.blockedBy)
  if blocked then table.insert(chips, chipElement(blocked)) end
  return chips
end

--[==[ The board, the overview and Focus carry tabindex="-1", so a click on an empty
-- part gives them the focus. Without it the editor takes the focus: its text
-- cursor shows on top of the widget, and what is typed next goes into the
-- page. tl.clicked is the widget that got the focus this way, or nil. ]==]
local WIDGETS = ".tl-board, .tl-projects, .tl-focus"

-- SilverBullet draws a widget again as a new element and nothing has the focus
-- then: Tab, Enter and the like would change the page. Give it to the new one.
function tl.refocus()
  local was, doc = tl.clicked, js.window.document
  if not was or was.isConnected or doc.activeElement ~= doc.body then return end
  local all = doc.querySelectorAll("#sb-main ." .. was.classList.item(0))
  for i = 0, all.length - 1 do
    local new = all.item(i)
    if new.getAttribute("data-project") == was.getAttribute("data-project")
        and new.getAttribute("data-key") == was.getAttribute("data-key") then
      new.focus(js.tojs({ preventScroll = true }))
      tl.clicked = new
      return
    end
  end
end

--[==[ SilverBullet's shortcuts do nothing while something inside the editor has
-- the focus, but they work while nothing has. So with the focus on a widget
-- or a control in one, key event `e` is sent once more, from the page body: a key with Ctrl,
-- Cmd or Alt, Alt with left or right, a function key, and the key after one of
-- those, for shortcuts like Ctrl+. n. Not the ones that edit the page at its
-- text cursor, which is out of sight; ' and " do that in every combination.
-- With Caps Lock on, Shift gives the small letter, and SilverBullet takes
-- Ctrl+Shift+D for Ctrl+D.
--
-- The task panel lets no key out (tl.panelKey), so it needs the same, on any
-- of its controls; in a field, only what is typed with Ctrl or Cmd, and the
-- key after that. ]==]
tl.pageEditKeys = { ctrl = "abcdhitvxyz ", ctrlshift = "ahsvxyz8*.>:", ctrlalt = "cm", alt = "" }
function tl.passKey(e)
  if not e.isTrusted or not e.target.closest or not e.target.closest(WIDGETS .. ", .tl-pop") then return end
  local key, mod = string.lower(e.key), e.ctrlKey or e.metaKey
  local second = tl.shortcutAt and clock() - tl.shortcutAt < 4 -- as long as SilverBullet waits
  if e.target.matches("input") and not second and (not mod or string.len(key) > 1) then return end
  if string.len(key) > 1 then
    if key == "control" or key == "shift" or key == "alt" or key == "meta" then return end
    tl.shortcutAt = nil
    if not (e.altKey and (key == "arrowleft" or key == "arrowright")) and not string.match(key, "^f%d+$") then return end
  else
    tl.shortcutAt = nil
    if key == "'" or key == '"' then return end
    if mod or e.altKey then
      local edits = tl.pageEditKeys[(mod and "ctrl" or "") .. (e.altKey and "alt" or e.shiftKey and "shift" or "")]
      if mod and e.shiftKey and not e.altKey and e.key == key then edits = edits .. tl.pageEditKeys.ctrl end
      -- the key by its place too, as SilverBullet does for other alphabets
      local base = e.keyCode >= 48 and e.keyCode <= 90 and string.lower(string.char(e.keyCode)) or key
      if string.find(edits, key, 1, true) or string.find(edits, base, 1, true) then return end
    elseif not second then
      return
    end
  end
  local copy = js.new(js.window.KeyboardEvent, "keydown", js.tojs({
    key = e.key, code = e.code, keyCode = e.keyCode, which = e.which, location = e.location, ["repeat"] = e["repeat"],
    ctrlKey = e.ctrlKey, metaKey = e.metaKey, altKey = e.altKey, shiftKey = e.shiftKey,
    bubbles = true, cancelable = true,
  }))
  if not js.window.document.body.dispatchEvent(copy) then
    e.preventDefault()
    tl.shortcutAt = clock()
  end
end

--[==[ A card that moves or is drawn again takes the focus of its control with it
-- until the new one has it. A key pressed in that moment would change the page
-- at the text cursor, so for two seconds a key that goes to nothing is
-- dropped (tl.keysHeld, set where a card with the focus moves or is redrawn).
-- Not a shortcut with Ctrl, Cmd or Alt, nor the key after it. ]==]
function tl.dropKey(e)
  if not tl.keysHeld or e.target ~= js.window.document.body or not e.isTrusted then return end
  if clock() - tl.keysHeld > 2 then tl.keysHeld = nil; return end
  local key = e.key
  if key == "Escape" or key == "Control" or key == "Shift" or key == "Alt" or key == "Meta" then return end
  local edits = key == "Backspace" or key == "Delete" or key == "Enter"
  if (e.ctrlKey or e.metaKey or e.altKey) and not edits then tl.chordAt = clock(); return end
  local chord = tl.chordAt
  tl.chordAt = nil
  if chord and clock() - chord < 4 and not edits then return end
  e.preventDefault()
  e.stopPropagation()
end

--[==[ A key pressed in the task panel `pop`, after its controls had it. The panel is
-- outside the editor, and SilverBullet gives the editor every key pressed
-- there: Tab would indent the line at the text cursor, Enter split it. Tab
-- goes round in the panel; past its last control it would get to the page. ]==]
function tl.panelKey(e, pop)
  e.stopPropagation()
  if e.key ~= "Tab" then return end
  local first, last = pop.querySelector(".tl-pop-title"), pop.querySelector(".tl-pop-done")
  if e.shiftKey and (e.target == first or e.target == pop) then
    e.preventDefault()
    last.focus()
  elseif not e.shiftKey and e.target == last then
    e.preventDefault()
    first.focus()
  end
end

--[==[ The control last used in an open card, so that the card's next rebuild
-- can give it keyboard focus back: { page, sel, at }. `sel` is a selector, or
-- the control's place among the card's controls. ]==]
tl.cardControls = "summary, button, input, select, a"
local function noteUsed(page, sel)
  tl.lastUsed = { page = page, sel = sel, at = clock() }
end

-- Focus control `b` of card `el`. A card in a folded column cannot be seen, so
-- it cannot have the focus: then the line that unfolds the column gets it.
local function focusInCard(el, b)
  b.focus(js.tojs({ preventScroll = true }))
  if js.window.document.activeElement == b then return end
  local fold = el.closest("details:not(.tl-card)")
  local head = fold and fold.querySelector("summary")
  if head then head.focus(js.tojs({ preventScroll = true })) end
end

-- Focus that control in the rebuilt card `el`, if nothing else has focus and
-- it was used in the last few seconds.
local function restoreFocus(el, page)
  local u = tl.lastUsed
  if not u or u.page ~= page or clock() - u.at > 5 then return end
  local a = js.window.document.activeElement
  if a and a.tagName ~= "BODY" then return end
  local b
  if type(u.sel) == "number" then b = el.querySelectorAll(tl.cardControls).item(u.sel) else b = el.querySelector(u.sel) end
  if not b then return end
  -- Chrome scrolls to a date field all the same: put the board and the page back
  local board, page = el.closest(".tl-board"), js.window.client.editorView.scrollDOM
  local left, top = board.scrollLeft, page.scrollTop
  focusInCard(el, b)
  if board.scrollLeft ~= left then board.scrollLeft = left end
  if page.scrollTop ~= top then page.scrollTop = top end
end

-- Note the control of an open card that has the focus. False when none has.
function tl.noteFocused()
  local a = js.window.document.activeElement
  local card = a and a.closest(".tl-card")
  local all = card and card.querySelectorAll(tl.cardControls)
  for i = 0, card and all.length - 1 or -1 do
    if all.item(i) == a then
      noteUsed(card.getAttribute("data-page"), i)
      return true
    end
  end
  return false
end

--[==[ Called when a board of `project` is about to be drawn again: wait while a
-- date is being typed in it, as the new board would have the field without
-- what was typed. The control that has the focus then gets it back. ]==]
function tl.beforeRedraw(project)
  local function onBoard(el)
    local board = el and el.isConnected and el.closest(".tl-board")
    return board and board.getAttribute("data-project") == project
  end
  while onBoard(tl.typingDate) do pause(100) end
  if onBoard(js.window.document.activeElement) then
    tl.noteFocused()
    tl.keysHeld = clock()
  end
end

--[==[ A board card for source task `t`, with its subtasks `subs`. Open, it shows
-- the task's state, dates, blocker and progress, and a button to the task page; the
-- task's notes and subtasks stay on that page. The form is built the first
-- time the card opens, so drawing a board reads no task page. A card the
-- user left open is drawn open, and fills itself the same way; `project`, the
-- board's, tells it from the task's card on another board of the page. ]==]
local function card(t, now, subs, project)
  local chips = cardChips(t, now, subs)
  local page = t.page
  local key = "card:" .. project .. ":" .. page
  local title = tl.titleText(t.name, page)
  local filled = false
  return dom.details {
    class = "tl-card",
    open = openAttr(key),
    draggable = "true",
    ["data-page"] = page,
    ["data-state"] = t.state,
    ["data-cat"] = tl.taskCategory(t),
    ["data-project"] = projectOf(t) or "",
    -- progress from subtasks, kept for tl.refreshCard, which has no subtasks
    ["data-auto"] = tostring(taskProgress(nil, subs) or ""),
    ["data-title"] = title,
    ontoggle = function(e)
      noteOpen(key, e.target.open)
      if filled or not e.target.open then return end
      filled = true
      local slot = e.target.querySelector(".tl-card-notes")
      -- the state, for changing it without a drag: the card moves at once
      slot.appendChild(stateButtons(e.target.getAttribute("data-state"), function(state, button)
        noteUsed(page, ".tl-pop-state" .. attrSelector("data-state", state))
        local ok, edit = tl.changeState(page, state, button)
        return ok and not (edit and edit.repeated)
      end))
      -- after a date or progress change, redraw the card's chips in place
      slot.appendChild(attrForm(page, tl.taskAttrs(page), subs, function(key)
        -- the next control may have the focus by now
        if not tl.noteFocused() then noteUsed(page, ".tl-attrs " .. attrSelector("data-key", key)) end
        tl.refreshCard(page)
        tl.refreshStates()
      end))
      restoreFocus(e.target, page)
    end,
    -- a drag of the slider, or over text, in the open part is not one of the card
    onmousedown = function(e)
      e.currentTarget.draggable = not e.target.closest(".tl-card-body")
    end,
    -- what else can be dragged, selected text or a link, stays where it is
    ondragstart = function(e)
      if e.target ~= e.currentTarget then return e.preventDefault() end
      tl.dragged = page
      e.dataTransfer.setData("text/plain", page)
      e.currentTarget.classList.add("tl-dragging")
    end,
    ondragend = function(e)
      tl.dragged = nil
      e.currentTarget.classList.remove("tl-dragging")
      tl.clearMarker()
    end,
    dom.summary {
      class = "tl-card-head",
      dom.span { class = "tl-icon", ["data-tl-state"] = shownState(t.state) },
      dom.span { class = "tl-title", title = title, tl.titleElement(title, page) },
      dom.span { class = "tl-chips", table.unpack(chips) },
    },
    dom.div {
      class = "tl-card-body",
      dom.div { class = "tl-card-notes" },
      dom.div {
        class = "tl-actions",
        dom.button { class = "tl-button", onclick = function() editor.navigate(page) end, "View full task" },
        dom.button { class = "tl-button tl-delete", onclick = function(e)
          tl.popoverBack, tl.popoverWidget = e.target.closest("button"), e.target.closest(WIDGETS)
          tl.deleteTaskPage(page)
          tl.focusBackSoon()
        end, "Delete" },
      },
    },
  }
end

--[==[ Show on `board` how many of its open cards the project page does not list
-- (data-unlisted, see tl.board), on the button that adds them. Finished
-- tasks do not count: a list of what there is to do can do without them. Nor do
-- those being deleted, whose cards are hidden until the board is drawn again. ]==]
local UNLISTED = '.tl-card[data-unlisted]:not([data-cat="done"], [data-cat="cancelled"], .tl-col-closed *)'
function tl.unlistedCards(board)
  local out, cards = {}, board.querySelectorAll(UNLISTED)
  for i = 0, cards.length - 1 do
    if not tl.deleting[cards.item(i).getAttribute("data-page")] then table.insert(out, cards.item(i)) end
  end
  return out
end
function tl.recountUnlisted(board)
  local b = board and board.querySelector(".tl-unlisted")
  if not b then return end
  local n = #tl.unlistedCards(board)
  b.querySelector(".tl-unlisted-n").textContent = tostring(n)
  if n == 0 then b.setAttribute("hidden", "") else b.removeAttribute("hidden") end
end

--[==[ Update a column's count after cards moved in or out of it, the number of
-- backlog cards its Show backlog button reports, and the board's number of
-- cards that are not in the list. ]==]
function tl.recount(col)
  if not col then return end
  local n = col.querySelectorAll(".tl-card").length
  col.querySelector(".tl-count").textContent = tostring(n)
  local fold = col.querySelector(".tl-fold-head")
  if fold then fold.textContent = tostring(n) .. " closed" end
  local toggle = col.querySelector(".tl-bl-toggle")
  if toggle then
    toggle.setAttribute("data-n", tostring(col.querySelectorAll('.tl-card[data-cat="backlog"]').length))
  end
  tl.recountUnlisted(col.closest(".tl-board"))
end

--[==[ Show card `el` in `state`: move it to that state's column on its board if
-- the column changes, and redraw its icon, the chip of an unknown state and
-- the counts. The page is not written. ]==]
local function placeCard(el, state)
  local board = el.closest(".tl-board")
  local key = tl.columnOf(state)
  local target = board and board.querySelector(".tl-col" .. attrSelector("data-col", key) .. " .tl-cards")
  if not target then return end
  local fromCol = el.closest(".tl-col")
  if fromCol.getAttribute("data-col") ~= key then
    -- moving an element takes the focus from it: give it back
    local had = js.window.document.activeElement
    if not el.contains(had) then had = nil end
    -- the last one finished comes first
    if key == "closed" then target.prepend(el) else target.appendChild(el) end
    if had then
      tl.keysHeld = clock()
      focusInCard(el, had)
    end
  end
  el.querySelector(".tl-icon").setAttribute("data-tl-state", shownState(state))
  el.setAttribute("data-state", state)
  el.setAttribute("data-cat", tl.categoryOf(state))
  local chip, now = el.querySelector(".tl-unknown"), unknownChip(state)
  if chip then chip.remove() end
  if now then el.querySelector(".tl-chips").prepend(now) end
  tl.markStateButtons(el, state)
  tl.recount(fromCol)
  tl.recount(target.closest(".tl-col"))
end

-- Redraw the chips of task page `page`'s cards on screen, from the page's
-- current attributes: after its dates or progress changed in a form.
function tl.refreshCard(page)
  local cards = js.window.document.querySelectorAll(".tl-card" .. attrSelector("data-page", page))
  if cards.length == 0 then return end
  local attrs = tl.taskAttrs(page)
  for i = 0, cards.length - 1 do
    local el = cards.item(i)
    local auto = el.getAttribute("data-auto")
    local t = tl.cleanAttrs({
      page = page,
      state = el.getAttribute("data-state"),
      done = attrs.done or el.getAttribute("data-cat") == "done",
      due = attrs.due, scheduled = attrs.scheduled,
      completed = attrs.completed, cancelled = attrs.cancelled, ["repeat"] = attrs["repeat"],
      progress = attrs.progress, blockedBy = attrs.blockedBy,
    })
    t.progress = t.progress or auto
    local span = el.querySelector(".tl-chips")
    span.innerHTML = ""
    for _, c in ipairs(cardChips(t, today(), nil)) do span.appendChild(c) end
  end
end

--[==[ Move every card of `page` to its state's column at once, then write the
-- task page; with `expect`, only while the task is in that state (an Undo).
-- When the write fails the cards go back and control `el` says why. Returns
-- the state the task had and the edit, for `undo` (see tl.setTaskPageState), or nil. ]==]
function tl.moveCard(page, state, el, expect, undo)
  local cards = js.window.document.querySelectorAll(".tl-card" .. attrSelector("data-page", page))
  local was = {}
  for i = 0, cards.length - 1 do
    local c = cards.item(i)
    was[i] = c.getAttribute("data-state")
    -- one that repeats does not go to Done, but to do again
    if undo or not (tl.categoryOf(state) == "done" and c.querySelector(".tl-chips .tl-repeat:not(.tl-odd)")) then
      placeCard(c, state)
    end
  end
  local old, why = tl.setTaskPageState(page, state, expect, undo)
  if not old then
    for i = 0, cards.length - 1 do placeCard(cards.item(i), was[i]) end
    tl.failed(el, why)
    return nil
  end
  tl.clearFailed(el)
  local now = why and why.repeated and why.state or state
  for i = 0, cards.length - 1 do
    if cards.item(i).getAttribute("data-state") ~= now then placeCard(cards.item(i), now) end
  end
  if why or undo then tl.refreshCard(page) end -- its dates
  tl.refreshStates()
  return old, why
end

--[==[ Give task page `page` the state `state` from widget control `el`: the
-- cards move at once, and when the page is not the open one a notification
-- offers to undo it. Returns true when it was written, and the edit.
--
-- A second click on Done within a second does nothing: a task that repeats is open again
-- after the first, and would go on to the date after the next. ]==]
function tl.changeState(page, state, el)
  local again = tl.doneClick
  tl.doneClick = tl.categoryOf(state) == "done" and { page = page, at = clock() } or nil
  if again and tl.doneClick and again.page == page and clock() - again.at < 1 then return false end
  local old, edit = tl.moveCard(page, state, el)
  if tl.doneClick then tl.doneClick.at = clock() end
  if not old then return false end
  if old ~= state then
    tl.sayMoved(page, tl.titleOf(page), state, edit, function() return tl.undoState(page, old, state, edit) end)
  end
  return true, edit
end

--[==[ Say that the task on `page` titled `title` was given `state`, and offer `undo`. On the
-- open page that shows, except for a task that repeats: it does not close. `edit` is
-- what the change wrote. ]==]
function tl.sayMoved(page, title, state, edit, undo, always)
  local rep = edit and edit.repeated
  if edit and edit.unread then
    editor.flashNotification("Could not repeat: \"" .. edit.unread .. "\" is not an interval", "error")
  end
  if not rep and not always and page == editor.getCurrentPage() then return end
  changed(rep and named(title) .. " done. " .. (edit.next or "Its date cannot be read: it stays as it is") or named(title) .. " moved to " .. tl.labelOf(state), undo)
end

-- Undo a state change (`edit` is what it wrote): `old` back, while the task is still
-- in `state`.
function tl.undoState(page, old, state, edit)
  tl.doneClick = nil
  local rep = edit and edit.repeated
  if not tl.moveCard(page, old, nil, rep and edit.state or state, edit) then return end
  if rep and tl.popoverPage == page then
    tl.reopenPopover()
  elseif tl.popoverPage == page then tl.markStateButtons(tl.popover, old) end
  return true
end

-- the task page a list item links to first, or nil: a projection
local function projectionOn(line)
  local page = linkItem(line)
  return page and startsWith(page, tl.taskFolder()) and page or nil
end

--[==[ Whether the list item at line `at` of `ls` holds only the link it starts with:
-- links to projects, attributes, an $anchor, a comment and a full stop may
-- follow, other text makes it a note. So does an indented line that its text goes
-- on over, not one at the margin: a paragraph, or a widget, without a blank line. ]==]
function tl.onlyLink(ls, at)
  local s = string.sub(ls[at], #itemMark(ls[at]) + 1)
  -- the lines its text goes on over
  local i, numbered = at + 1, inNumbered(ls, at)
  while ls[i] and indentOf(ls[i]) > indentOf(ls[at]) and not startsBlock(ls[i], numbered) do
    s, i = s .. " " .. ls[i], i + 1
  end
  -- the title can have single brackets in it
  local link = string.match(s, "^%[%[[^%]]*%]%]") or string.match(s, "^%[%[[^%]|]+|.-%]%]")
  if not link then return false end
  s = string.sub(s, #link + 1)
  if s == "" then return true end -- most of them
  s = string.gsub(withoutAttrs(string.gsub(s, "<!%-%-.-%-%->", "")), "%[%[([^%]|]+)[^%]]*%]%]", function(p)
    return startsWith(tl.pageOf(p), tl.projectFolder()) and "" or "x"
  end)
  s = string.gsub(s, "%s%$[%a_][%w_-]*", "")
  return string.find(s, "^%s*%.?%s*$") ~= nil
end

-- The headings among the lines `ls`: line number -> level. A "# comment" in a
-- code block is none, nor is a #tag, nor anything in an HTML comment.
function tl.headingsIn(ls)
  local out, fence, comment = {}, nil, 0
  -- the column where the text of a list item starts, from its itemMark
  local function textCol(mark) return indentOf(mark) + #string.match(mark, "^[ \t]*(.*)$") end
  for i, l in ipairs(ls) do
    -- the code block of a list item ends with the item, closed or not
    if fence and fence.col > 0 and string.find(l, "%S") and indentOf(l) < fence.col then fence = nil end
    if not fence and i > comment and string.find(l, "<!--", 1, true) then
      local open = string.match(string.sub(l, #(itemMark(l) or "") + 1), "^ ? ? ?<!%-%-(.*)$")
      -- up to the line that closes it; one that is never closed hides nothing
      for j = i, open and #ls or 0 do
        if string.find(j == i and open or ls[j], "-->", 1, true) then comment = j; break end
      end
    end
    if i <= comment then
      -- no heading and no code block
    elseif startsWith(l, "#") then
      local marks = string.match(l, "^(#+)%s")
      if marks and #marks <= 6 and not fence then out[i] = #marks end
    elseif fence then
      local tick = string.match(l, "^%s*(```+)%s*$") or string.match(l, "^%s*(~~~+)%s*$")
      if tick and startsWith(tick, fence.tick) then fence = nil end
    elseif string.find(l, "```", 1, true) or string.find(l, "~~~", 1, true) then
      local mark = itemMark(l)
      local rest = string.sub(l, #(mark or "") + 1)
      local tick = string.match(rest, "^%s*(```+)[^`]*$") or string.match(rest, "^%s*(~~~+)")
      if tick then
        fence = { tick = tick, col = mark and textCol(mark) or 0 }
        -- which item it is in
        for j = i - 1, mark and i or 1, -1 do
          local above = itemMark(ls[j])
          if above and textCol(above) <= indentOf(l) then fence.col = textCol(above); break end
          if not above and string.find(ls[j], "^%S") then break end
        end
      end
    end
  end
  return out
end

--[==[ The lines under the page's Tasks heading (or the heading `title`), up to the
-- next heading of its level or above: the heading's line and the last one, or
-- nil without one. `heads` is tl.headingsIn(ls), when the caller has it already. ]==]
local function tasksSection(ls, title, heads)
  local pattern = "^#+%s+" .. (title or "Tasks") .. "%s*$"
  local head, level
  heads = heads or tl.headingsIn(ls)
  for i, l in ipairs(ls) do
    if heads[i] then
      if head and heads[i] <= level then return head, i - 1 end
      if not head and string.match(l, pattern) then head, level = i, heads[i] end
    end
  end
  if head then return head, #ls end
end

--[==[ The lines of the project page's updates, as a set of their numbers: what is
-- under Updates, except a Tasks heading there, and under a dated heading with a
-- health anywhere. An update that starts with a link to a task,
-- `- [[Tasks/x]] is done`, is no list of tasks, and nothing moves its lines.
-- Also the lines of the Tasks part, as tasksSection. ]==]
function tl.updateLines(ls)
  local out, heads = {}, tl.headingsIn(ls)
  local head, stop = tasksSection(ls, nil, heads)
  local from, to = tasksSection(ls, "Updates", heads)
  local dated = false
  for i, l in ipairs(ls) do
    if heads[i] then dated = tl.updateOn(l) ~= nil end
    local tasks = head and from and head > from and i >= head and i <= stop
    if dated or (from and i >= from and i <= to and not tasks) then out[i] = true end
  end
  return out, head, stop
end

--[==[ The task pages in the project page's lists, each with the line that gives its
-- card a place: under the Tasks heading the first item with only its link, else
-- the first one with more text; else, in any other list, the first item with only
-- its link. Elsewhere an item with more text,
-- `- [[Tasks/x]] waits for Bob`, is a note, with all that is nested under it: it
-- lists nothing, and nothing moves it or is added next to it. ]==]
local function listedOn(ls)
  local out, noted, others = {}, {}, {}
  local updates, head, stop = tl.updateLines(ls)
  local i = 1
  while i <= #ls do
    local p = projectionOn(ls[i])
    if p and not updates[i] then
      local tasks = head and i > head and i <= stop
      if tl.onlyLink(ls, i) then
        if tasks then out[p] = out[p] or i else others[p] = others[p] or i end
      elseif tasks then
        noted[p] = noted[p] or i
      else
        i = itemEnd(ls, i)
      end
    end
    i = i + 1
  end
  for p, at in pairs(noted) do out[p] = out[p] or at end
  for p, at in pairs(others) do out[p] = out[p] or at end
  return out
end

-- The same for the page itself, which gives the board its order; nil when it
-- cannot be read.
local function listOrder(project)
  local ok, text = pcall(tl.read, project)
  return ok and text and listedOn(splitLines(text)) or nil
end

--[==[ Give list item `item`, its lines, the kind of marker of the item `line` that
-- it goes next to, `below` it or above: a bullet or a number. A number other
-- than 1 after a bullet starts no item but goes on the text before it. Lines
-- nested in the item move in when the new marker is too wide for them. ]==]
function tl.matchMarker(item, line, below)
  local number, sep = string.match(line, "^%s*(%d+)([.)])")
  if isNumbered(item[1]) == (number ~= nil) then return end
  local mark = number and tostring(tonumber(number) + (below and 1 or 0)) .. sep or string.match(line, "^%s*([-*+])")
  local lead, old = string.match(item[1], "^([ \t]*)(%S+)")
  local from, least = indentOf(lead), nil
  item[1] = lead .. mark .. string.sub(item[1], #lead + #old + 1)
  if not number then return end
  local function nested(l) return string.find(l, "%S") and indentOf(l) > from end
  for i = 2, #item do
    if nested(item[i]) then least = math.min(least or 99, indentOf(item[i]) - from) end
  end
  for i = 2, #item do
    if nested(item[i]) then item[i] = string.rep(" ", math.max(0, #mark + 1 - least)) .. item[i] end
  end
end

--[==[ Add the lines of a projection to the end of the project page's task list:
-- the one under its Tasks heading, else the last list that lists a task, else
-- under a new `## Tasks`; never to an update or a note. They go after what is
-- nested under the item before them. ]==]
local function appendToList(ls, item)
  if type(item) == "string" then item = { item } end
  local updates, head, stop = tl.updateLines(ls)
  local last
  for _, i in pairs(listedOn(ls)) do
    if i >= (head or 1) and i <= (stop or #ls) and i > (last or 0) then last = i end
  end
  -- all that the Tasks part lists may have its place in another list
  for i = head and not last and head or #ls + 1, stop or #ls do
    if projectionOn(ls[i]) and not updates[i] then last = i end
  end
  local at
  if last then
    -- the top-level item it is in
    while indentOf(ls[last]) > 0 do
      local up = last - 1
      while up >= 1 and (not itemMark(ls[up]) or indentOf(ls[up]) >= indentOf(ls[last])) do up = up - 1 end
      if up < 1 then break end
      last = up
    end
    at = itemEnd(ls, last)
    -- a numbered item that only has tasks under it is no neighbour to follow,
    -- but the number right below would become text after a bullet
    if projectionOn(ls[last]) or not isNumbered(ls[last]) or isNumbered(ls[at + 1] or "") then
      tl.matchMarker(item, ls[last], true)
    end
  else
    if not head then
      while #ls > 0 and string.match(ls[#ls], "^%s*$") do table.remove(ls) end
      table.insert(ls, "")
      table.insert(ls, "## Tasks")
      head, stop = #ls, #ls
    end
    at = stop
    for i = stop, head + 1, -1 do
      if updates[i] then at = i - 1 end
    end
    while at > head and string.match(ls[at], "^%s*$") do at = at - 1 end
    -- one blank line before the list and one after it
    if ls[at + 1] == nil or string.find(ls[at + 1], "%S") then table.insert(ls, at + 1, "") end
    at = at + 1
    if ls[at + 1] ~= nil and string.find(ls[at + 1], "%S") then table.insert(ls, at + 1, "") end
  end
  for j, l in ipairs(item) do table.insert(ls, at + j, l) end
end

--[==[ Right under text only the number 1 starts a list item. Where the one at line
-- `at` of `ls`, new there or with its neighbour gone, would become part of the
-- text above it, it gets that number. ]==]
function tl.keepItem(ls, at)
  local above = ls[at - 1]
  if not above or not string.find(above, "%S") or not isNumbered(ls[at] or "") then return end
  if not itemMark(above) and startsBlock(above, true) then return end
  -- the first line of that text
  local k = at - 1
  while k > 1 and not itemMark(ls[k]) and string.find(ls[k - 1], "%S") do k = k - 1 end
  -- indented, also after a blank line, it is in the item above that it lines up with
  local col = not itemMark(ls[k]) and indentOf(ls[k]) or nil
  while col and k > 0 do
    local mark = itemMark(ls[k])
    if mark and indentOf(mark) + #string.match(mark, "^[ \t]*(.*)$") <= col then break end
    -- text at the margin that is not a further line of an item ends the list
    if not mark and string.find(ls[k], "^%S") and (startsBlock(ls[k], true) or not string.find(ls[k - 1] or "", "%S")) then
      k = 0
    else
      k = k - 1
    end
  end
  if k == 0 or not inNumbered(ls, k) then ls[at] = string.gsub(ls[at], "%d+", "1", 1) end
end

--[==[ Put list item `item`, its lines, into `ls` next to the item at line `beside`:
-- `below` all that is nested under it, or right above it. It takes that one's
-- indentation and kind of marker. ]==]
function tl.placeBeside(ls, item, beside, below)
  local at = below and itemEnd(ls, beside) + 1 or beside
  local from, lead = indentOf(item[1]), string.match(ls[beside], "^[ \t]*")
  for j, l in ipairs(item) do
    if string.find(l, "%S") then item[j] = lead .. outdent(l, from) end
  end
  tl.matchMarker(item, ls[beside], below)
  for j, l in ipairs(item) do table.insert(ls, at + j - 1, l) end
  tl.keepItem(ls, at)
end

--[==[ Move a projection in the project page's list, with everything nested under
-- it, to just before `beforePage`, else just after `afterPage`, else to the
-- end of the list. `above` are the cards above it, { { page =, title = } }, for
-- when the page lists neither neighbour. A listed card shows before all that are
-- not listed, so to stay where it was dropped it needs those above it listed too:
-- each goes after the one above it, where its place among the listed ones is, or
-- with none to the end of the list. One without a title is not added. Only the
-- line that gives the card its place moves (listedOn), not another that names it.
-- Returns the page's text before and after; nil when nothing changed. ]==]
function tl.reorder(project, page, alias, beforePage, afterPage, above)
  return editLines(project, function(ls)
    local function find(p) return p and listedOn(ls)[p] end
    local listed = listedOn(ls)
    if not beforePage and not afterPage and listed[page] then return false end
    if not listed[beforePage or ""] and not listed[afterPage or ""] then
      local last
      for _, c in ipairs(above or {}) do
        if listed[c.page] then
          last = c.page
        elseif c.title then
          local item = { "- " .. tl.linkTo(c.page, c.title) }
          local now = listedOn(ls)
          local at, own = now[last or ""], now[page]
          -- not under the moved card, which would take it along
          if at and own and at > own and at <= itemEnd(ls, own) then at = own end
          if at then tl.placeBeside(ls, item, at, true) else appendToList(ls, item) end
          last = c.page
        end
      end
      afterPage = last
    end
    local at = find(page)
    if not at then
      local item = { "- " .. tl.linkTo(page, alias or page) }
      local before, after = find(beforePage), find(afterPage)
      if before or after then tl.placeBeside(ls, item, before or after, not before) else appendToList(ls, item) end
      return
    end
    --[==[ an item with more text gives no place outside the Tasks part: there it goes
    -- under a new line with only the link. When cards are nested in it, only its
    -- text does: what is under a note lists nothing ]==]
    local plain = tl.onlyLink(ls, at)
    local item, from = {}, indentOf(ls[at])
    for _ = at, itemEnd(ls, at) do table.insert(item, table.remove(ls, at)) end
    tl.keepItem(ls, at)
    local before, after = find(beforePage), find(afterPage)
    -- the neighbours are nested under the item itself, or not listed: leave it
    if not before and not after then return false end
    local _, head, stop = tl.updateLines(ls)
    local to = before or after
    if not plain and not (head and to > head and to <= stop) then
      local own, least, cards = 1, 99, false
      while item[own + 1] and not startsBlock(item[own + 1], isNumbered(item[1])) do own = own + 1 end
      for j = own + 1, #item do
        if string.find(item[j], "%S") then least = math.min(least, indentOf(item[j])) end
        cards = cards or projectionOn(item[j]) ~= nil
      end
      for j, l in ipairs(item) do
        if j > own and cards then item[j] = outdent(l, least - 2)
        elseif string.find(l, "%S") then item[j] = "  " .. outdent(l, from) end
      end
      item[1] = string.gsub(item[1], "^  %d+", "  1")
      table.insert(item, 1, "- " .. tl.linkTo(page, alias or page))
    end
    tl.placeBeside(ls, item, to, not before)
  end)
end

-- Put `page` back to `before`, while it still is `after`.
local function restorePage(page, before, after)
  return withPage(page, function()
    local now = tl.read(page)
    if now == before then return true end -- with Ctrl+Z
    if now ~= after then return false end
    tl.write(page, before)
    return true
  end)
end

--[==[ Note on every board of `project` on screen which cards its page lists now:
-- after Throughline changed the list, and when the page is indexed after an
-- edit, which does not draw the board again. ]==]
function tl.relist(project)
  local boards = js.window.document.querySelectorAll(".tl-board" .. attrSelector("data-project", project))
  if boards.length == 0 then return end
  local listed = listOrder(project)
  if not listed then return end
  for i = 0, boards.length - 1 do
    local cards = boards.item(i).querySelectorAll(".tl-card")
    for j = 0, cards.length - 1 do
      local c = cards.item(j)
      if listed[c.getAttribute("data-page")] then c.removeAttribute("data-unlisted")
      else c.setAttribute("data-unlisted", "1") end
    end
    tl.recountUnlisted(boards.item(i))
  end
end

--[==[ The "2 not in the list" button `el` under a board: add the open cards that
-- the project page does not list to its list of tasks, in the order the board
-- shows them. The page is read again first, so one listed meanwhile is not
-- added twice. Undo is offered on the open page as well: Ctrl+Z needs the
-- cursor in the text, and the list may be out of sight. ]==]
function tl.addToList(project, el)
  local shown = {}
  for _, c in ipairs(tl.unlistedCards(el.closest(".tl-board"))) do
    local page, title = c.getAttribute("data-page"), c.getAttribute("data-title")
    table.insert(shown, { page = page, title = title ~= "" and title or basename(page) })
  end
  local added
  local ok, before, after = pcall(editLines, project, function(ls)
    added = {}
    local listed = listedOn(ls)
    for _, t in ipairs(shown) do
      if not listed[t.page] then
        appendToList(ls, "- " .. tl.linkTo(t.page, t.title))
        table.insert(added, t)
      end
    end
    return #added > 0
  end)
  if not ok then return tl.failed(el, "Could not change the list on " .. project .. ": " .. tostring(before)) end
  tl.clearFailed(el)
  tl.relist(project)
  if not before then
    editor.flashNotification("Already in the list")
    return
  end
  local what = #added == 1 and named(added[1].title) or (#added .. " tasks")
  changed(what .. " added to the list", function()
    local done, back = pcall(restorePage, project, before, after)
    if not (done and back) then
      return tl.failed(nil, "Could not undo the list on " .. project .. ": " ..
        (done and "the page has changed since" or tostring(back)))
    end
    tl.relist(project)
    return true
  end)
end

--[==[ Drag and drop. While a card is dragged over a column, a marker line shows
-- where it will land; the drop puts the card there, changes its state if the
-- column changed, and moves its projection on the project page to match. ]==]
function tl.clearMarker()
  local m = js.window.document.querySelector(".tl-drop-marker")
  if m then m.remove() end
end

-- put the marker before the first card whose middle is below the pointer
function tl.placeMarker(list, y)
  local doc = js.window.document
  local m = doc.querySelector(".tl-drop-marker")
  if not m then
    m = doc.createElement("div")
    m.className = "tl-drop-marker"
  end
  local cards = list.querySelectorAll(".tl-card")
  for i = 0, cards.length - 1 do
    local c = cards.item(i)
    if not c.classList.contains("tl-dragging") then
      local r = c.getBoundingClientRect()
      if y < r.top + r.height / 2 then
        list.insertBefore(m, c)
        return
      end
    end
  end
  list.appendChild(m)
end

--[==[ Land the dragged card `page` at the marker in column `columnKey`, element
-- `col`; in Done it goes to the top and the project page's list stays as it is. Everything is looked up on col's board: a page can show several
-- boards, and the same card on more than one. A card from another board is
-- not taken. When a write fails the card goes back to where it was; when it
-- changed another page than the open one, a notification offers to undo
-- the move, with what it changed on the open one. ]==]
function tl.dropCard(page, columnKey, project, col)
  local board = col.closest(".tl-board")
  local el = board.querySelector(".tl-card" .. attrSelector("data-page", page))
  local m = board.querySelector(".tl-drop-marker")
  if not el then tl.clearMarker(); return end
  el.classList.remove("tl-dragging")
  local fromCol = el.closest(".tl-col")
  local fromKey = fromCol.getAttribute("data-col")
  local home, homeNext = el.parentNode, el.nextSibling
  local state = tl.columnState(columnKey)
  local beforePage, afterPage
  local above = {}
  if columnKey == "closed" then
    tl.clearMarker()
  elseif m then
    local n = m.nextElementSibling
    if n and n.getAttribute("data-page") == page then n = n.nextElementSibling end
    local p = m.previousElementSibling
    if p and p.getAttribute("data-page") == page then p = p.previousElementSibling end
    beforePage = n and n.getAttribute("data-page")
    afterPage = p and p.getAttribute("data-page")
    m.parentNode.insertBefore(el, m)
    m.remove()
    local cards = el.parentNode.querySelectorAll(".tl-card")
    for i = 0, cards.length - 1 do
      local c = cards.item(i)
      local p = c.getAttribute("data-page")
      if p == page then break end
      if not tl.deleting[p] then
        table.insert(above, { page = p, title = c.getAttribute("data-title") })
      end
    end
  end
  local old, edit
  if fromKey ~= columnKey then
    old, edit = tl.moveCard(page, state, el)
    if not old then
      home.insertBefore(el, homeNext)
      return
    end
    tl.recount(fromCol)
  end
  if not project then return end
  local title = el.getAttribute("data-title")
  local ok, before, after = true, nil, nil
  -- Done is in the order the tasks were finished, and the list does without them
  if columnKey ~= "closed" then
    ok, before, after = pcall(tl.reorder, project, page, title, beforePage, afterPage, above)
  end
  if not ok then
    if not old then home.insertBefore(el, homeNext) end
    return tl.failed(el, "Could not change the order on " .. project .. ": " .. tostring(before))
  end
  if before then tl.relist(project) end
  local here = editor.getCurrentPage()
  local stateChanged = old and old ~= state
  local orderChanged = before ~= nil
  -- Undo takes back all of it, also what is on the open page
  local function undo()
    if stateChanged and not tl.undoState(page, old, state, edit) then return end
    if orderChanged then
      local done, back = pcall(restorePage, project, before, after)
      if not (done and back) then
        return tl.failed(nil, "Could not undo the order on " .. project .. ": " ..
          (done and "the page has changed since" or tostring(back)))
      end
      tl.relist(project)
    end
    return true
  end
  if stateChanged then
    tl.sayMoved(page, title, state, edit, undo, orderChanged and project ~= here)
  elseif orderChanged and project ~= here then
    changed(named(title) .. " reordered", undo)
  end
end

-- The Hide backlog button: hides backlog-category cards on every board, and
-- remembers that in this browser, for all projects.
local HIDE_BACKLOG_KEY = "throughline.hideBacklog"

function tl.toggleBacklog(el)
  local hide = not el.closest(".tl-board").classList.contains("tl-hide-backlog")
  local boards = js.window.document.querySelectorAll(".tl-board")
  for i = 0, boards.length - 1 do
    local b = boards.item(i)
    if hide then b.classList.add("tl-hide-backlog") else b.classList.remove("tl-hide-backlog") end
  end
  storeSet(HIDE_BACKLOG_KEY, hide and "1" or "0")
end

--[==[ Write a task page for `text` in `state`, linked to `project` when there is
-- one, and add its projection to the project page's list. Returns the page.
-- When only the list could not be written that is an error, or with
-- `partly` the reason, returned after the page. ]==]
local function createTask(text, state, project, partly)
  local target = tl.taskFolder() .. tl.slugFor(text)
  local line = "- [" .. state .. "] " .. text
  if project and not tl.linksTo(tl.wordsOf(text), project) then line = line .. " [[" .. project .. "]]" end
  createTaskPage(target, line .. "\n")
  local why
  if project then
    local item = "- " .. tl.linkTo(target, tl.plainText(text))
    local ok, err = pcall(editLines, project, function(ls) appendToList(ls, item) end)
    if not ok then
      if not partly then error(tostring(err), 0) end
      why = "The task page exists, do not create it again. It is not listed on " .. project
        .. " (" .. tostring(err) .. "): add " .. item .. " there"
    end
  end
  tl.noteState(target, state)
  return target, why
end

--[==[ The New task button at the end of the To do column. Asks for the task,
-- writes its task page (linked to the project, in the column's state), adds
-- the projection to the project page's list, and puts the card on the board. ]==]
function tl.newTaskCard(project, columnKey, el)
  local text = newTaskText(editor.prompt("New task in " .. basename(project), ""))
  if not text then return end
  local state = tl.columnState(columnKey) or " "
  local ok, target = pcall(createTask, text, state, project)
  if not ok then return tl.failed(el, "Could not create the task: " .. tostring(target)) end
  tl.clearFailed(el)
  local col = el.closest(".tl-col")
  local t = { page = target, ref = target, name = text, state = state, links = { project } }
  col.querySelector(".tl-cards").appendChild(card(t, today(), {}, project))
  tl.recount(col)
  editor.flashNotification(named(tl.plainText(text)) .. " created")
end

--[==[ A board column. opts: `closed` folds its cards under a "N closed" summary;
-- `iconState` is the state whose icon heads the column; `backlog` adds the
-- Hide backlog button; `newTask` adds the New task button. ]==]
local function column(title, columnKey, cards, project, opts)
  local closed = opts.closed
  local list = dom.div { class = "tl-cards", table.unpack(cards) }
  if closed then
    local key = "fold:" .. (project or "")
    list = dom.details {
      class = "tl-fold",
      open = openAttr(key),
      ontoggle = function(e) noteOpen(key, e.target.open) end,
      dom.summary { class = "tl-fold-head", tostring(#cards) .. " closed" },
      list,
    }
  end
  return dom.div {
    class = closed and "tl-col tl-col-closed" or "tl-col",
    ["data-col"] = columnKey,
    -- Only a card dragged in this window (tl.dragged) lands here. Refusing the
    -- rest also keeps the browser from opening a file let go over the board.
    ondragover = function(e)
      e.preventDefault()
      if not tl.dragged then
        e.dataTransfer.dropEffect = "none"
        return
      end
      local l = e.currentTarget.querySelector(".tl-cards")
      -- a card has no place of its own in Done
      if closed then tl.clearMarker() elseif l and l.offsetParent then tl.placeMarker(l, e.clientY) end
    end,
    ondrop = function(e)
      e.preventDefault()
      local page = tl.dragged
      tl.dragged = nil
      if not page or e.dataTransfer.getData("text/plain") ~= page then tl.clearMarker(); return end
      tl.dropCard(page, columnKey, project, e.currentTarget)
    end,
    dom.div {
      class = "tl-col-head",
      dom.span { class = "tl-icon", ["data-tl-state"] = shownState(opts.iconState or "x") },
      dom.span { class = "tl-col-title", dom.text(title) },
      dom.span { class = "tl-count", tostring(#cards) },
      opts.backlog and dom.button {
        class = "tl-bl-toggle",
        title = "Hide or show backlog tasks",
        ["data-n"] = tostring(opts.backlog),
        onclick = function(e) tl.toggleBacklog(e.target) end,
        dom.span { class = "tl-bl-hide", "Hide backlog" },
        dom.span { class = "tl-bl-show", "Show backlog" },
      } or dom.span {},
    },
    list,
    opts.newTask and dom.button {
      class = "tl-newtask",
      onclick = function(e) tl.newTaskCard(project, columnKey, e.target) end,
      "New task",
    } or dom.span {},
  }
end

--[==[ How far the boards are scrolled sideways: place -> pixels. A board drawn again
-- is a new element, at its first column. tl.onEditorChange calls tl.keepScroll,
-- which scrolls it to where the old one was before that shows. ]==]
tl.boardScroll = tl.boardScroll or {}

-- The place of board `el`: the open page, its project, and which of the boards
-- in the page's text it is, as a page can have two of one project.
function tl.boardPlace(el)
  local place = el.getAttribute("data-place")
  if place then return place end
  local client = js.window.client
  local view = client.editorView
  local _, nth = string.gsub(view.state.sliceDoc(0, view.posAtDOM(el)), "throughline%.board", "")
  place = client.currentName() .. "\t" .. nth .. "\t" .. el.getAttribute("data-project")
  el.setAttribute("data-place", place)
  return place
end

function tl.noteScroll(el)
  if not el.isConnected then return end
  local left = el.scrollLeft
  tl.boardScroll[tl.boardPlace(el)] = left > 0 and left or nil
end

-- A board added or removed above another of its project changes which one that is:
-- give the boards on screen their places again. Called before a board is drawn.
function tl.placeBoards()
  if not next(tl.boardScroll) then return end
  local boards, moved = js.window.document.querySelectorAll("#sb-main .tl-board[data-place]"), {}
  for i = 0, boards.length - 1 do
    local el = boards.item(i)
    local place = el.getAttribute("data-place")
    el.removeAttribute("data-place")
    table.insert(moved, { el = el, left = tl.boardScroll[place] })
    tl.boardScroll[place] = nil
  end
  for _, b in ipairs(moved) do tl.boardScroll[tl.boardPlace(b.el)] = b.left end
end

function tl.keepScroll()
  if not next(tl.boardScroll) then return end
  local boards = js.window.document.querySelectorAll("#sb-main .tl-board")
  for i = 0, boards.length - 1 do
    local el = boards.item(i)
    local left = el.scrollLeft == 0 and tl.boardScroll[tl.boardPlace(el)]
    if left then el.scrollLeft = left end
  end
end

--[==[ ${throughline.board()}: the board of the page it is on, or of `project`.
-- Cards follow the page's list of projections; unlisted ones go last, by due,
-- and a button under the board adds them to the list. A card that is not in
-- the page's lists has data-unlisted. ]==]
function tl.board(project)
  if type(project) == "table" then
    if project.project == nil and next(project) ~= nil then
      return widget.htmlBlock(dom.div { class = "tl-focus-empty", dom.text("Use throughline.board(\"Projects/Name\")") })
    end
    project = project.project
  end
  local given = tl.option(project)
  project = given or widgetPage()
  tl.beforeRedraw(project)
  local now = today()
  local sources, tasks = tl.sources(nil), {}
  for _, t in ipairs(sources) do
    if contains(t.links, project) then table.insert(tasks, t) end
  end
  if given and #tasks == 0 and not pageExists(project) then
    return widget.htmlBlock(dom.div { class = "tl-focus-empty", dom.text(projectProblem(project)) })
  end
  local listed = listOrder(project)
  local rank = listed or {}
  table.sort(tasks, function(a, b)
    local ra, rb = rank[a.page], rank[b.page]
    if ra and rb then return ra < rb end
    if ra or rb then return ra ~= nil end
    local da, db = a.due or "9999", b.due or "9999"
    if da ~= db then return da < db end
    return a.page < b.page -- the same at every draw
  end)
  local pages = {}
  for _, t in ipairs(tasks) do pages[#pages + 1] = t.page end
  local subs = subtasksByPage(sources, pages)
  local function cardOf(t)
    local el = card(t, now, subs[t.page], project)
    if listed and not listed[t.page] then el.setAttribute("data-unlisted", "1") end
    return el
  end
  -- columns holding a backlog state get the Hide backlog button; the column
  -- of the first planned state gets New task
  local backlogCols, newTaskCol = {}, nil
  for _, st in ipairs(tl.states()) do
    local cat = tl.categoryOf(st.state)
    if cat == "backlog" then backlogCols[tl.columnOf(st.state)] = true end
    if cat == "planned" and not newTaskCol then newTaskCol = tl.columnOf(st.state) end
  end
  -- one column per distinct `column` (or label) of the open states, in order
  local cols, seen = {}, {}
  for _, st in ipairs(tl.states()) do
    local key = st.column or st.label
    if not tl.isClosedState(st.state) and not seen[key] then
      seen[key] = true
      local cards, backlog = {}, 0
      for _, t in ipairs(tasks) do
        if not isClosed(t) and tl.columnOf(t.state) == key then
          table.insert(cards, cardOf(t))
          if tl.categoryOf(t.state) == "backlog" then backlog = backlog + 1 end
        end
      end
      table.insert(cols, column(key, key, cards, project, {
        iconState = st.state,
        -- or an unknown state that counts as backlog, so it can be shown again
        backlog = (backlogCols[key] or backlog > 0) and backlog or nil,
        newTask = key == newTaskCol,
      }))
    end
  end
  -- the last one finished first; those without a date after them, in the order above
  local finished, closed = {}, {}
  for i, t in ipairs(tasks) do
    if isClosed(t) then table.insert(finished, { t = t, on = tl.closedOn(t) or "", at = i }) end
  end
  table.sort(finished, function(a, b)
    if a.on ~= b.on then return a.on > b.on end
    return a.at < b.at
  end)
  for _, f in ipairs(finished) do table.insert(closed, cardOf(f.t)) end
  table.insert(cols, column("Done", "closed", closed, project, { closed = true, iconState = "x" }))
  local hideBacklog = storeGet(HIDE_BACKLOG_KEY) == "1"
  table.insert(cols, dom.button {
    class = "tl-unlisted",
    title = "Add these tasks to the list on " .. project,
    onclick = function(e) tl.addToList(project, e.target.closest(".tl-unlisted")) end,
    dom.span { class = "tl-unlisted-n", "0" },
    dom.text(" not in the list "),
    dom.span { class = "tl-unlisted-add", "Add" },
  })
  local board = dom.div {
    class = hideBacklog and "tl-board tl-hide-backlog" or "tl-board",
    ["data-project"] = project,
    tabindex = "-1", -- see WIDGETS
    onscroll = function(e) tl.noteScroll(e.currentTarget) end,
    table.unpack(cols),
  }
  tl.recountUnlisted(board)
  tl.beforeRedraw(project) -- typing can have begun meanwhile
  pcall(tl.placeBoards)
  -- a block widget: SilverBullet keeps its height while the page loads, and
  -- puts no empty text lines round it as it does round an inline one
  return widget.htmlBlock(board)
end

--[==[ -------------------------------------------------------------------------
-- Projects
--
-- A project is a page tagged #project. Its `status:` frontmatter names one of
-- the configured project statuses; each status has a category (backlog,
-- planned, started, paused, completed, canceled) that decides where the
-- overview puts it. Health comes from dated update headings on the page:
--
--   ## Updates
--   ### 2026-10-19 [health: at-risk]
--   Waiting on a delivery.
--------------------------------------------------------------------------- ]==]

local healthLabels = { ["on-track"] = "On track", ["at-risk"] = "At risk", ["off-track"] = "Off track" }

-- "On track", "on_track" and "ontrack" all become "on-track"
local function normHealth(h)
  h = string.gsub(string.lower(trim(tl.option(h) or "")), "[%s_]+", "-")
  if h == "ontrack" then h = "on-track" end
  if h == "atrisk" then h = "at-risk" end
  if h == "offtrack" then h = "off-track" end
  return h
end

-- every page tagged #project, outside Library/. The index looks the tag up,
-- so this costs as much as there are projects, not pages.
function tl.projectList()
  local out = {}
  for _, p in ipairs(query[[from index.pages("project")]]) do
    if not startsWith(p.name, "Library/") then table.insert(out, p) end
  end
  return out
end

-- the configured status a project page's `status:` names, matched on the
-- status key or its label; no status means the first started one
function tl.statusOf(p)
  local statuses = tl.projectStatuses()
  local label = tl.option(p.status)
  local want = label and string.lower(trim(label))
  if not want or want == "" then
    for _, s in ipairs(statuses) do
      if s.category == "started" then return s end
    end
    return statuses[1] or { status = "active", label = "Active", category = "started" }
  end
  for _, s in ipairs(statuses) do
    if string.lower(s.status) == want or string.lower(s.label) == want then return s end
  end
  -- an unknown status gets its own section, treated as started
  return { status = want, label = label, category = "started", unknown = true }
end

-- Newest update first. Post update writes at the top, so of two on one day the
-- one higher on the page is the newer.
local function newerFirst(a, b)
  if a.date ~= b.date then return a.date > b.date end
  return a.pos < b.pos
end

-- The date and health of the update that heading `line` starts, or nil.
function tl.updateOn(line)
  local date, health = tl.dateOf(string.match(line, "^#+%s+(%d%d%d%d%-%d%d?%-%d%d?)")), ""
  for _, a in ipairs(date and attrsIn(line) or {}) do
    if a.key == "health" then health = normHealth(unquote(a.value)) end
  end
  if health ~= "" then return date, health end
  return nil
end

--[==[ `### 2026-10-19 [health: at-risk]` headings and the text under each, newest
-- first, read from the page text. The overview uses this only for the text,
-- when a card opens; dates and health come from the index (indexedUpdates). ]==]
function tl.updatesOf(text)
  local ups, cur = {}, nil
  local ls = splitLines(text)
  local heads = tl.headingsIn(ls)
  for i, line in ipairs(ls) do
    local date, health = tl.updateOn(heads[i] and line or "")
    if date then
      cur = { date = date, health = health, lines = {}, pos = #ups }
      table.insert(ups, cur)
    elseif heads[i] then
      cur = nil
    elseif cur then
      table.insert(cur.lines, line)
    end
  end
  for _, u in ipairs(ups) do u.text = trim(table.concat(u.lines, "\n")) end
  table.sort(ups, newerFirst)
  return ups
end

--[==[ The same updates for every page in the set `pages`, without their text,
-- from one query: SilverBullet indexes each heading with its attributes.
-- Page name -> updates, newest first. ]==]
local function indexedUpdates(pages)
  local out = {}
  for _, h in ipairs(tl.allOf("health")) do
    local date = pages[h.page] and tl.dateOf(string.match(tl.textOf(h.name) or "", "^%s*(%d%d%d%d%-%d%d?%-%d%d?)"))
    local health = normHealth(h.health)
    if date and health ~= "" then
      out[h.page] = out[h.page] or {}
      table.insert(out[h.page], { date = date, health = health, pos = h.pos or #out[h.page] })
    end
  end
  for _, ups in pairs(out) do
    table.sort(ups, newerFirst)
  end
  return out
end

--[==[ what the health pill shows: the latest health, or stale or missing when an
-- active project's latest update is older than the cadence; nothing for
-- finished projects ]==]
function tl.healthOf(status, ups, now)
  if status.category == "completed" or status.category == "canceled" then
    return { key = "none", label = "No update expected" }
  end
  local u = ups[1]
  if not u then return { key = "none", label = "No updates" } end
  local age = daysAgo(u.date, now) or 0
  local days = tl.updateDays()
  local label = healthLabels[u.health] or u.health
  if status.category == "started" then
    if age > 2 * days then
      return { key = "missing", label = "Update missing", health = u.health, age = age }
    end
    if age > days then
      return { key = u.health, label = label, stale = true, age = age }
    end
  end
  return { key = u.health, label = label, age = age }
end

-- A YAML value on one line as { value =, comment = }: without its quotes, and
-- the comment after it with the space before that.
local function yamlRead(raw)
  local q = string.match(raw, "^%s*([\"'])")
  if q then
    -- "it\"s" and 'it''s' have the quote itself in them
    local first = string.find(raw, q, 1, true) + 1
    local p, v = first, ""
    while p <= #raw do
      local c, nextc = string.sub(raw, p, p), string.sub(raw, p + 1, p + 1)
      if (q == "\"" and c == "\\") or (q == "'" and c == q and nextc == q) then
        v = v .. nextc
        p = p + 2
      elseif c == q then
        return { value = v, comment = string.match(string.sub(raw, p + 1), "^(%s+#.-)%s*$") or "" }
      else
        v = v .. c
        p = p + 1
      end
    end
  end
  local at = string.find(raw, "%s+#")
  if not at then return { value = trim(raw), comment = "" } end
  return { value = trim(string.sub(raw, 1, at - 1)), comment = string.match(string.sub(raw, at), "^(.-)%s*$") }
end

-- `value` as YAML: in quotes unless it is plain words or a plain number
local function yamlWrite(value)
  value = tostring(value)
  if value == "" then return value end
  local word = string.lower(value)
  local plain = string.find(value, "^[%w_][%w_ ./%-]*$") and not string.find(value, " $")
    and not contains({ "true", "false", "null", "yes", "no", "on", "off" }, word)
  -- 0x1F, 1e3, 1_000 and 007 would be read back as other numbers
  if plain and string.find(value, "^%d") then
    plain = string.find(value, "^[1-9]%d*$") or string.find(value, "^%d$")
  end
  if plain then return value end
  value = string.gsub(value, "\\", "\\\\")
  return "\"" .. string.gsub(value, "\"", "\\\"") .. "\""
end

--[==[ Where frontmatter `key` is in `text`: the line ending of the block, the
-- first and last character of the key's line with its continuation lines
-- (nil when missing), and where the closing `---` starts. nil when the text
-- has no complete frontmatter block. Walks the block line by line, so an
-- empty block, a closing `---` at the end of the file and CRLF line ends all
-- count. Only a top-level key counts, also a quoted one. Its value goes on
-- over indented lines, blank lines before those, and, when nothing follows
-- the colon, a list at the margin. ]==]
local function frontmatterFind(text, key)
  local nl = string.match(text, "^%-%-%-(\r?\n)")
  if not nl then return nil end
  local name = escapePattern(key)
  local keyPats = { "^" .. name .. "%s*:", "^\"" .. name .. "\"%s*:", "^'" .. name .. "'%s*:" }
  local pos, from, to = 4 + #nl, nil, nil
  local open, list = false, false
  while pos <= #text do
    local e = string.find(text, "\n", pos, true)
    local l = string.sub(text, pos, e or #text)
    if string.match(l, "^%-%-%-%s*$") then return nl, from, to, pos end
    if open and (string.match(l, "^[ \t]+%S") or (list and string.match(l, "^%-%s"))) then
      to = e
    elseif open and not string.find(l, "%S") then
      -- a blank line: the value's own only if more of it follows
    elseif not from then
      for _, pat in ipairs(keyPats) do
        local _, colon = string.find(l, pat)
        if colon and not from then
          from, to, open = pos, e, true
          list = not string.find(string.sub(l, colon + 1), "%S")
        end
      end
    else
      open = false
    end
    if not e then break end
    pos = e + 1
  end
end

--[==[ `text` with frontmatter `key` set to `value`, adding the key, or the whole
-- frontmatter block, when missing. A nil `value` takes the key out. A
-- `key:` written as a list is replaced whole; a comment after a one-line
-- value stays. ]==]
local function frontmatterSet(text, key, value)
  local nl, from, to, close = frontmatterFind(text, key)
  if value == nil then
    if not from then return text end
    return string.sub(text, 1, from - 1) .. string.sub(text, (to or #text) + 1)
  end
  value = yamlWrite(value)
  if not nl then return "---\n" .. key .. ": " .. value .. "\n---\n" .. text end
  if from then
    local line = string.match(string.sub(text, from, to), "^[^:]*:([^\r\n]*)\r?\n?$")
    local comment = line and yamlRead(line).comment or ""
    return string.sub(text, 1, from - 1) .. key .. ": " .. value .. comment .. nl .. string.sub(text, to + 1)
  end
  return string.sub(text, 1, close - 1) .. key .. ": " .. value .. nl .. string.sub(text, close)
end

--[==[ Set a project's status; nil takes `status:` out. Returns the status it
-- had (false when none) and { was =, now = }, the lines it was on before and
-- after (nil when there were none), for tl.undoProjectStatus; or nil and why
-- nothing was written. With `expect` (a status, or false), writes only while
-- the page still has that status (an Undo).
--
-- Not object.update: on an empty frontmatter block it writes a second block. ]==]
function tl.setProjectStatus(project, status, expect)
  return attempt(project, function()
    local text = tl.read(project)
    if string.find(text, "^%-%-%-\r?\n%s*{") then
      return nil, "The frontmatter of " .. project .. " is written in { }. Set its status by hand."
    end
    local _, from, to = frontmatterFind(text, "status")
    local cur = false
    if from then
      cur = yamlRead(string.match(string.sub(text, from, to), "^[^:]*:([^\r\n]*)")).value
    end
    if expect ~= nil and cur ~= expect then return nil, project .. " has changed since. Nothing was changed." end
    local new = frontmatterSet(text, "status", status)
    tl.write(project, new)
    local _, at, to2 = frontmatterFind(new, "status")
    return cur, { was = from and string.sub(text, from, to), now = at and string.sub(new, at, to2) }
  end)
end

--[==[ Undo a change to `status` that returned `old` and `edit`: put the old lines
-- back as they were, also a list or a comment, while the page still has the
-- lines the change wrote; else only the old status, while it has the new one. ]==]
function tl.undoProjectStatus(project, old, status, edit)
  if edit.was and edit.now then
    local back, why = attempt(project, function()
      local text = tl.read(project)
      local _, from, to = frontmatterFind(text, "status")
      if not from or string.sub(text, from, to) ~= edit.now then return false end
      tl.write(project, string.sub(text, 1, from - 1) .. edit.was .. string.sub(text, to + 1))
      return true
    end)
    if back ~= false then return back, why end
    if string.find(edit.was, "\n.") then return nil, project .. " has changed since. Nothing was changed." end
  end
  local back, why = tl.setProjectStatus(project, old or nil, status)
  if back == nil then return nil, why end
  return true
end

-- Page name -> position of its first [[link]] in `text`. Orders the overview's
-- cards the way the page it sits on links to the projects, if it does.
local function mentionOrder(text)
  local rank, n = {}, 0
  for target in string.gmatch(text or "", "%[%[([^%]|]+)") do
    local name = tl.pageOf(target)
    if not rank[name] then n = n + 1; rank[name] = n end
  end
  return rank
end

--[==[ Time logged against a project: `[time: 2h30m]` on any list item or task
-- that links to it. The day is the item's own `date`, else the ISO date in
-- its page's name (journal pages). A time that cannot be read counts as none
-- and is in `odd`, with its page. ]==]
local function timeEntries()
  local out, seen = {}, {}
  local function add(o)
    if o.time and not seen[o.ref] then
      seen[o.ref] = true
      local day = tl.dateOf(o.date) or string.match(o.page, "(%d%d%d%d%-%d%d%-%d%d)")
      local minutes = minutesOf(o.time)
      table.insert(out, { links = o.links or {}, minutes = minutes or 0, day = day,
        odd = not minutes and "[time: " .. tl.textOf(o.time) .. "] on " .. o.page or nil })
    end
  end
  for _, o in ipairs(tl.allOf("time")) do add(o) end
  for _, o in ipairs(tl.allOf("task")) do
    if o.time then add(o) end
  end
  return out
end

-- How many days ahead the "Due in 7 days" stat looks.
local SOON_DAYS = 7

--[==[ `list` (tasks or time entries) grouped by the pages in the set `pages`
-- that each one links to: page name -> list. One pass over the list, rather
-- than one per project; an entry linking a page twice counts once. ]==]
local function byLinkedPage(list, pages)
  local out = {}
  for _, o in ipairs(list) do
    local seen = {}
    for _, l in ipairs(o.links or {}) do
      if pages[l] and not seen[l] then
        seen[l] = true
        out[l] = out[l] or {}
        table.insert(out[l], o)
      end
    end
  end
  return out
end

--[==[ Everything the overview shows, per project, gathered once per render:
-- status, updates, health, its tasks counted per board column, progress,
-- overdue and due-soon counts, the next due task, time logged and the latest
-- change to the project page or any of its task pages. Nothing here reads a
-- page: the text of the latest update is read when its card opens. ]==]
local function projectData(now)
  local projects, names = tl.projectList(), {}
  for _, p in ipairs(projects) do names[p.name] = true end
  local tasksOf = byLinkedPage(tl.sources(nil), names)
  local timesOf = byLinkedPage(timeEntries(), names)
  local updatesOf = indexedUpdates(names)
  local wk = weekStart(now)
  local monthAgo = addDays(now, -27)
  local out = {}
  for _, p in ipairs(projects) do
    local d = { page = p, name = p.name, title = basename(p.name), status = tl.statusOf(p) }
    d.updates = updatesOf[p.name] or {}
    d.health = tl.healthOf(d.status, d.updates, now)
    d.tasks = tasksOf[p.name] or {}
    local counts, open, done, cancelled, overdue, soon = {}, 0, 0, 0, 0, 0
    local doneWeek, doneMonth = 0, 0
    local nextDue, nextTask
    local last = tostring(p.lastModified or "")
    local soonEnd = addDays(now, SOON_DAYS)
    for _, t in ipairs(d.tasks) do
      local cat = tl.taskCategory(t)
      local col = isClosed(t) and "closed" or tl.columnOf(t.state)
      counts[col] = (counts[col] or 0) + 1
      if cat == "done" then
        done = done + 1
      elseif cat == "cancelled" then cancelled = cancelled + 1
      else
        open = open + 1
        if t.due then
          local due = tostring(t.due)
          if due < now then overdue = overdue + 1 elseif due <= soonEnd then soon = soon + 1 end
          if not nextDue or due < nextDue then nextDue, nextTask = due, t end
        end
      end
      -- a task that repeats is open again, but was done
      local on = cat == "done" and tl.closedOn(t) or t.lastCompleted
      if on and on <= now then
        if on >= wk then doneWeek = doneWeek + 1 end
        if on >= monthAgo then doneMonth = doneMonth + 1 end
      end
      local m = tostring(t.pageLastModified or "")
      if m > last then last = m end
    end
    d.counts, d.open, d.done, d.overdue, d.soon = counts, open, done, overdue, soon
    d.doneWeek, d.doneMonth = doneWeek, doneMonth
    d.total = #d.tasks - cancelled
    d.progress = d.total > 0 and math.floor(done * 100 / d.total + 0.5) or nil
    d.nextDue, d.nextTask, d.lastActivity = nextDue, nextTask, last
    local week, month, all = 0, 0, 0
    d.oddTimes = {}
    for _, e in ipairs(timesOf[p.name] or {}) do
      all = all + e.minutes
      if e.day and e.day <= now then
        if e.day >= wk then week = week + e.minutes end
        if e.day >= monthAgo then month = month + e.minutes end
      end
      if e.odd then table.insert(d.oddTimes, e.odd) end
    end
    d.time = { week = week, month = month, all = all }
    table.insert(out, d)
  end
  return out
end

-- the board columns, in board order, with the state whose icon stands for each
local function boardColumns()
  local cols, seen = {}, {}
  for _, st in ipairs(tl.states()) do
    local key = tl.isClosedState(st.state) and "closed" or (st.column or st.label)
    if not seen[key] then
      seen[key] = true
      table.insert(cols, { key = key, label = key == "closed" and "Done" or key, state = key == "closed" and "x" or st.state })
    end
  end
  return cols
end

-- the coloured dot and word for a health from tl.healthOf
local function healthPill(h)
  local cls = "tl-health"
  if h.stale then cls = cls .. " tl-stale" end
  local title = h.label
  if h.age then title = title .. ", updated " .. ago(addDays(today(), -h.age), today()) end
  return dom.span { class = cls, ["data-health"] = h.key, title = title, dom.span { class = "tl-health-dot" }, dom.text(h.label) }
end

--[==[ A ring filled to `pct` percent; the stylesheet draws it from --tl-pct. Without
-- a percentage none of the project's `tasks` counts: there are none, or all are
-- cancelled. ]==]
local function progressRing(pct, tasks)
  if not pct then
    return dom.span { class = "tl-progress tl-progress-none", dom.text(tasks > 0 and "All cancelled" or "No tasks") }
  end
  return dom.span {
    class = "tl-progress",
    title = pct .. "% of tasks done",
    style = "--tl-pct:" .. pct,
    dom.span { class = "tl-ring" },
    dom.text(pct .. "%"),
  }
end

-- the status dropdown on an expanded card; changing it moves the card
local function statusSelect(d)
  local options = {}
  for _, s in ipairs(tl.projectStatuses()) do
    local o = { value = s.status, dom.text(s.label) }
    if s.status == d.status.status then o.selected = "selected" end
    table.insert(options, dom.option(o))
  end
  if d.status.unknown then
    table.insert(options, dom.option { value = d.status.status, selected = "selected", dom.text(d.status.label) })
  end
  local name = d.name
  local shown = d.status.status
  return dom.select {
    class = "tl-pstatus",
    title = "Project status",
    onclick = function(e) e.stopPropagation() end,
    onchange = function(e)
      local status = e.target.value
      if tl.changeProjectStatus(name, status, e.target, shown) ~= nil then shown = status end
    end,
    table.unpack(options),
  }
end

-- one label and value in the expanded card's grid of numbers
local function stat(label, value, cls)
  return dom.div { class = "tl-stat " .. (cls or ""), dom.span { class = "tl-stat-label", dom.text(label) }, dom.span { class = "tl-stat-value", dom.text(value) } }
end

-- The times of a project that could not be read (from timeEntries), in the
-- expanded card: the only one as written, or how many, and all in the tooltip.
function tl.oddTimes(odd)
  local el = stat("Time not counted", #odd == 1 and odd[1] or #odd .. " entries", "tl-bad")
  el.setAttribute("title", "Not a duration such as 2h30m, 1.5h or 45m:\n" .. table.concat(odd, "\n"))
  return el
end

-- The text under project `name`'s update `latest` (from indexedUpdates), read
-- from the page: under the newest one with that date and health.
local function updateText(name, latest)
  local ok, text = pcall(tl.read, name)
  local ups = tl.updatesOf(ok and text or "")
  local u = ups[1]
  for i = #ups, 1, -1 do
    if ups[i].date == latest.date and ups[i].health == latest.health then u = ups[i] end
  end
  local t = u and u.text or ""
  return dom.div { class = "tl-update-text", t ~= "" and t or "_No text._" }
end

-- A project card's expanded half: the latest update (a page read) and the
-- numbers. Built when the card opens, or at render for a card drawn open.
local function projectBody(d, now)
  local u = d.updates[1]
  local name = d.name
  local latest
  if u then
    latest = dom.div {
      class = "tl-update",
      dom.div {
        class = "tl-update-head",
        dom.span { class = "tl-update-date", dom.text(shortDate(u.date) .. " · " .. ago(u.date, now)) },
        healthPill({ key = u.health, label = healthLabels[u.health] or u.health }),
      },
      updateText(name, u),
    }
  else
    latest = dom.div { class = "tl-update tl-update-empty", "No updates yet. Post one with “Post update”." }
  end
  local nextDue = "–"
  if d.nextDue then nextDue = shortDate(d.nextDue) .. " · " .. tl.titleText(d.nextTask.name, d.nextTask.page) end
  return dom.div {
    class = "tl-pcard-body",
    latest,
    dom.div {
      class = "tl-stats",
      dom.div { class = "tl-stat", dom.span { class = "tl-stat-label", "Status" }, statusSelect(d) },
      stat("Progress", d.total > 0 and (d.done .. " of " .. d.total .. " done") or #d.tasks > 0 and "All cancelled" or "No task pages"),
      stat("Done this week", tostring(d.doneWeek)),
      stat("Done, 4 weeks", tostring(d.doneMonth)),
      stat("Open", tostring(d.open)),
      stat("Overdue", tostring(d.overdue), d.overdue > 0 and "tl-bad" or nil),
      stat("Due in " .. SOON_DAYS .. " days", tostring(d.soon)),
      stat("Next due", nextDue),
      stat("Time this week", fmtMinutes(d.time.week)),
      stat("Time, 4 weeks", fmtMinutes(d.time.month)),
      stat("Time, total", fmtMinutes(d.time.all)),
      stat("Updates", #d.updates > 0 and (#d.updates .. ", last " .. ago(d.updates[1].date, now)) or "none"),
      stat("Last activity", ago(d.lastActivity, now)),
      #d.oddTimes > 0 and tl.oddTimes(d.oddTimes) or nil,
    },
    dom.div {
      class = "tl-actions",
      dom.button { class = "tl-button", onclick = function() editor.navigate(name) end, "Open project" },
      dom.button { class = "tl-button", onclick = function() tl.postUpdate(name) end, "Post update" },
    },
  }
end

--[==[ In the overview all text but the update's own goes in with dom.text: a plain
-- string child of a dom element is run through SilverBullet's Markdown
-- renderer, which costs time for every word and changes text that only looks
-- like Markdown. (The cards are not SilverBullet's list rows, as in Focus: a
-- row has no room for the stats sheet.) ]==]

--[==[ A project card. Collapsed: name, health, progress, overdue count and tasks
-- per board column. Expanded: projectBody, built when the card first opens,
-- as board cards do. Clicking the name opens the project; clicking anywhere
-- else expands the card. ]==]
local function projectCard(d, now, cols)
  local counts = {}
  for _, c in ipairs(cols) do
    local n = d.counts[c.key] or 0
    table.insert(counts, dom.span {
      class = n == 0 and "tl-ccount tl-zero" or "tl-ccount",
      title = c.label .. ": " .. n,
      dom.span { class = "tl-icon", ["data-tl-state"] = shownState(c.state) },
      dom.text(tostring(n)),
    })
  end
  local name = d.name
  local open = openAttr("pcard:" .. name)
  local filled = open ~= nil
  return dom.details {
    class = "tl-pcard",
    open = open,
    ontoggle = function(e)
      noteOpen("pcard:" .. name, e.target.open)
      if filled or not e.target.open then return end
      filled = true
      e.target.appendChild(projectBody(d, now))
    end,
    ["data-project"] = name,
    ["data-cat"] = d.status.category,
    dom.summary {
      class = "tl-pcard-head",
      dom.div {
        class = "tl-pcard-top",
        dom.span { class = "tl-picon", ["data-cat"] = d.status.category, title = d.status.label },
        dom.a {
          class = "tl-pname",
          href = "/" .. name,
          onclick = function(e) e.preventDefault(); e.stopPropagation(); editor.navigate(name) end,
          dom.text(d.title),
        },
        dom.span { class = "tl-chev", dom.text("▾") },
      },
      dom.div {
        class = "tl-pcard-line",
        healthPill(d.health),
        progressRing(d.progress, #d.tasks),
        d.overdue > 0 and dom.span { class = "tl-chip tl-overdue", dom.text(d.overdue .. " overdue") } or nil,
        d.doneWeek > 0 and dom.span { class = "tl-chip tl-c-completed", dom.text(d.doneWeek .. " done this week") } or nil,
      },
      #d.tasks > 0 and dom.div { class = "tl-pcard-counts", table.unpack(counts) } or nil,
    },
    open and projectBody(d, now) or nil,
  }
end

-- the order of the overview's sections, by status category
local categoryRank = { started = 1, planned = 2, paused = 3, backlog = 4, completed = 5, canceled = 6 }

-- The label of project status `status`, or the status itself.
local function statusLabel(status)
  for _, s in ipairs(tl.projectStatuses()) do
    if s.status == status then return s.label end
  end
  return status
end

--[==[ Write a project's status, from the overview's select `el` (nil from the
-- command), and offer to undo it. When the write fails the select says why
-- and goes back to `shown`, the status it showed. Returns the status the
-- page had, or nil. ]==]
function tl.changeProjectStatus(project, status, el, shown)
  local old, why = tl.setProjectStatus(project, status)
  if old == nil then
    if el and shown then el.value = shown end
    tl.failed(el, why)
    return nil
  end
  tl.clearFailed(el)
  local cat
  for _, s in ipairs(tl.projectStatuses()) do
    if s.status == status then cat = s.category end
  end
  local card = el and el.closest(".tl-pcard")
  local root = el and el.closest(".tl-projects")
  if card and root and cat then
    card.setAttribute("data-cat", cat)
    local icon = card.querySelector(".tl-picon")
    if icon then icon.setAttribute("data-cat", cat) end
    local grid = root.querySelector(".tl-psection" .. attrSelector("data-status", status) .. " .tl-pgrid")
    if grid then
      grid.appendChild(card)
      tl.recountSections(root)
    end
  end
  local msg = named(basename(project)) .. " moved to " .. statusLabel(status)
  if old == status or project == editor.getCurrentPage() then
    editor.flashNotification(msg)
  else
    changed(msg, function()
      local back, err = tl.undoProjectStatus(project, old, status, why)
      if back == nil then return tl.failed(nil, "Could not undo: " .. err) end
      return true
    end)
  end
  return old
end

-- Update section counts, hide empty sections and update the number on the
-- "Show completed" button after a card moved.
function tl.recountSections(root)
  local secs = root.querySelectorAll(".tl-psection")
  local hidden = 0
  for i = 0, secs.length - 1 do
    local s = secs.item(i)
    local n = s.querySelectorAll(".tl-pcard").length
    s.querySelector(".tl-count").textContent = tostring(n)
    if n == 0 then s.classList.add("tl-empty") else s.classList.remove("tl-empty") end
    if s.classList.contains("tl-psection-closed") then hidden = hidden + n end
  end
  local b = root.querySelector(".tl-toggle-closed")
  if b then b.setAttribute("data-n", tostring(hidden)) end
end

-- the "Show completed" button: remembered per page in this browser
function tl.toggleClosed(el)
  local root = el.closest(".tl-projects")
  local on = not root.classList.contains("tl-show-closed")
  if on then root.classList.add("tl-show-closed") else root.classList.remove("tl-show-closed") end
  storeSet("throughline.showClosed:" .. editor.getCurrentPage(), on and "1" or "0")
end

--[==[ Whether Done and Dropped show: the reader's last Show/Hide completed
-- choice on the page ("1" or "0") wins over the showCompleted option, which
-- only sets where the page starts. ]==]
local function showsClosed(remembered, showCompleted)
  if remembered == "1" or remembered == "0" then return remembered == "1" end
  return showCompleted == true
end

-- ${throughline.projects()}: every project as a card, in sections by status.
-- opts.status limits it to some statuses, e.g. { status = { "active" } }.
function tl.projects(opts)
  if type(opts) ~= "table" then opts = { status = opts } end
  local now = today()
  local cols = boardColumns()
  local data = projectData(now)
  local host = editor.getCurrentPage()
  local okHost, hostText = pcall(tl.read, host)
  local rank = mentionOrder(okHost and hostText or "")
  table.sort(data, function(a, b)
    local ra, rb = rank[a.name], rank[b.name]
    if ra and rb then return ra < rb end
    if ra or rb then return ra ~= nil end
    local da, db = a.nextDue or "9999", b.nextDue or "9999"
    if da ~= db then return da < db end
    return a.title < b.title
  end)
  -- sections: configured statuses, then unknown ones, ordered by category
  local sections, byStatus = {}, {}
  local function section(s)
    if not byStatus[s.status] then
      byStatus[s.status] = { status = s, cards = {} }
      table.insert(sections, byStatus[s.status])
    end
    return byStatus[s.status]
  end
  for _, s in ipairs(tl.projectStatuses()) do section(s) end
  local only, unknown = {}, nil
  local finished = 0 -- how many of those are of a completed or canceled category
  for _, v in ipairs(type(opts.status) == "table" and opts.status or { opts.status }) do
    if tl.option(v) then
      local s = tl.statusOf({ status = v })
      table.insert(only, s.status)
      unknown = unknown or s.unknown
      if s.category == "completed" or s.category == "canceled" then finished = finished + 1 end
    end
  end
  local hiddenCount, shown = 0, 0
  for _, d in ipairs(data) do
    if #only == 0 or contains(only, d.status.status) then
      table.insert(section(d.status).cards, projectCard(d, now, cols))
      shown = shown + 1
    end
  end
  local order = {}
  for i, s in ipairs(sections) do order[s] = i end
  table.sort(sections, function(a, b)
    local ca, cb = categoryRank[a.status.category] or 9, categoryRank[b.status.category] or 9
    if ca ~= cb then return ca < cb end
    return order[a] < order[b]
  end)
  local nodes = {}
  for _, s in ipairs(sections) do
    local closed = s.status.category == "completed" or s.status.category == "canceled"
    if closed then hiddenCount = hiddenCount + #s.cards end
    local cls = "tl-psection"
    if closed then cls = cls .. " tl-psection-closed" end
    if #s.cards == 0 then cls = cls .. " tl-empty" end
    table.insert(nodes, dom.div {
      class = cls,
      ["data-status"] = s.status.status,
      dom.div {
        class = "tl-psection-head",
        dom.span { class = "tl-picon", ["data-cat"] = s.status.category },
        dom.span { class = "tl-psection-title", dom.text(s.status.label) },
        dom.span { class = "tl-count", dom.text(tostring(#s.cards)) },
      },
      dom.div { class = "tl-pgrid", table.unpack(s.cards) },
    })
  end
  -- an empty overview would not tell a status misspelt in the options
  local none
  if shown == 0 and #data > 0 then
    none = "No project has the status " .. table.concat(only, " or ") .. "."
    if unknown then
      local names = {}
      for _, s in ipairs(tl.projectStatuses()) do table.insert(names, s.status) end
      none = none .. " The statuses are " .. table.concat(names, ", ") .. "."
    end
  end
  -- naming a finished status asks for its projects; with no other there is
  -- nothing else to show, and no button to hide them
  local onlyFinished = finished > 0 and finished == #only
  local start = opts.showCompleted
  if start == nil then start = finished > 0 end
  local show = onlyFinished or showsClosed(storeGet("throughline.showClosed:" .. host), start)
  return widget.htmlBlock(dom.div { -- as for tl.board
    class = show and "tl-projects tl-show-closed" or "tl-projects",
    tabindex = "-1",
    dom.div {
      class = "tl-ptoolbar",
      dom.span { class = "tl-ptoolbar-title", dom.text("Projects") },
      dom.span { class = "tl-ptoolbar-count", dom.text(tostring(shown)) },
      dom.div {
        class = "tl-ptoolbar-buttons",
        onlyFinished and dom.span {} or dom.button {
          class = "tl-toggle-closed",
          ["data-n"] = tostring(hiddenCount),
          onclick = function(e) tl.toggleClosed(e.target) end,
          dom.span { class = "tl-when-hidden", "Show completed" },
          dom.span { class = "tl-when-shown", "Hide completed" },
        },
        dom.button { class = "tl-button", onclick = function() tl.newProject() end, "New project" },
      },
    },
    #data == 0 and dom.div {
      class = "tl-focus-empty",
      "No projects yet. Press New project, or tag any page #project. ",
      dom.button { class = "tl-button", onclick = function() tl.createDemoProject() end, "Create demo project" },
    } or none and dom.div { class = "tl-focus-empty", dom.text(none) } or dom.span {},
    table.unpack(nodes),
  })
end

-- The project a command acts on: the one given, else the open page if it is
-- a project, else one the user picks.
local function chooseProject(project, question)
  project = project or editor.getCurrentPage()
  local rows = {}
  for _, p in ipairs(tl.projectList()) do
    if p.name == project then return project end
    table.insert(rows, { name = p.name, icon = "folder" })
  end
  if #rows == 0 then
    editor.flashNotification("No projects yet: tag a page #project, or run Throughline: New project", "error")
    return nil
  end
  local choice = pick(question, rows)
  return choice and choice.name
end

--[==[ Throughline: Post update. Asks for a health and a line of text, and puts
-- the update first under `## Updates`, adding the heading if needed.
-- With `health` and `text` it asks and says nothing: it returns the project's
-- page name, or nil and why nothing was written. ]==]
function tl.postUpdate(project, health, text)
  local asks = health == nil and text == nil
  local h
  if asks then
    local nobody = unattended("throughline.postUpdate(project, health, text)")
    if nobody then return nil, nobody end
    project = chooseProject(project, "Post an update for which project?")
    if not project then return end
    h = pick("How is " .. basename(project) .. " going?", {
      { name = "On track", value = "on-track" },
      { name = "At risk", value = "at-risk" },
      { name = "Off track", value = "off-track" },
    })
    if not h then return end
    text = editor.prompt("Update for " .. basename(project) .. " (" .. h.name .. ")", "")
    if text == nil then return end
    if trim(text) == "" then
      editor.flashNotification("Give the update some text", "error")
      return
    end
  else
    local why = projectProblem(project)
    if why then return nil, why end
    h = { value = normHealth(health) }
    if not healthLabels[h.value] then return nil, "The health is on-track, at-risk or off-track" end
    if type(text) ~= "string" or trim(text) == "" then return nil, "Give the update some text" end
  end
  local block = "### " .. today() .. " [health: " .. h.value .. "]\n" .. trim(text) .. "\n"
  local ok, err = pcall(editLines, project, function(ls)
    local at
    local heads = tl.headingsIn(ls)
    for i, l in ipairs(ls) do
      if heads[i] and string.match(l, "^##%s+Updates%s*$") then at = i; break end
    end
    if not at then
      while #ls > 0 and string.match(ls[#ls], "^%s*$") do table.remove(ls) end
      table.insert(ls, "")
      table.insert(ls, "## Updates")
      at = #ls
    end
    -- newest first: right under the heading, one blank line on either side
    while ls[at + 1] and string.match(ls[at + 1], "^%s*$") do table.remove(ls, at + 1) end
    local ins = { "" }
    for _, l in ipairs(splitLines(block)) do table.insert(ins, l) end
    if ls[at + 1] then table.insert(ins, "") end
    for j, l in ipairs(ins) do table.insert(ls, at + j, l) end
  end)
  if not ok then
    if asks then error(err, 0) end
    return nil, tostring(err)
  end
  if asks then editor.flashNotification("Update posted to " .. basename(project)) end
  return project
end

-- Throughline: Set project status
function tl.pickProjectStatus(project)
  local nobody = unattended("throughline.setProjectStatus(project, status)")
  if nobody then return nil, nobody end
  project = chooseProject(project, "Set the status of which project?")
  if not project then return end
  local rows = {}
  for _, s in ipairs(tl.projectStatuses()) do table.insert(rows, { name = s.label, status = s.status, icon = tl.statusIcons[s.category] }) end
  local choice = pick("Status of " .. basename(project), rows)
  if choice then tl.changeProjectStatus(project, choice.status) end
end

--[==[ Why a project page cannot have this name, or nil. / [ and ] are our own
-- rule; the rest is SilverBullet 3.0.1's: it refuses # @ $ < > | and a name
-- ending in an extension such as .md, and never syncs a file whose name
-- starts with a dot. ]==]
local function projectNameError(name)
  if name == "" then return "Give the project a name" end
  if string.find(name, "[\r\n]") then return "A project name is one line" end
  if string.find(name, "[/|%[%]#@%$<>]") then
    return "A project name cannot contain / | [ ] # @ $ < or >"
  end
  if string.sub(name, 1, 1) == "." then return "A project name cannot start with ." end
  if string.find(name, "%.[A-Za-z0-9]+$") then
    return "A project name cannot end in an extension such as .md"
  end
end

--[==[ Throughline: New project, and the overview's New project button. With
-- `name` it asks and says nothing and opens no page: it returns the new page's
-- name, or nil and why there is none. `status` is a configured one, by default
-- the first started one. ]==]
function tl.newProject(name, status)
  local asks = name == nil
  local function refuse(why)
    if asks then editor.flashNotification(why, "error") end
    return nil, why
  end
  if asks then
    local nobody = unattended("throughline.newProject(name, status)")
    if nobody then return nil, nobody end
    name = editor.prompt("New project name", "")
    if not name then return end
    status = "active"
  elseif type(name) ~= "string" then
    return nil, "Use throughline.newProject(name, status)"
  elseif string.find(name, "\\", 1, true) then
    -- a Windows server makes a folder of it, and the page gets another name
    return nil, "A project name cannot contain \\"
  else
    local s = tl.statusOf({ status = status })
    if s.unknown then return nil, "No project status " .. tostring(status) .. ": see throughline.projectStatuses()" end
    status = s.status
  end
  name = trim(name)
  local err = projectNameError(name)
  if err then return refuse(err) end
  local page = tl.projectFolder() .. name
  if pageExists(page) then return refuse(page .. " already exists") end
  --[==[ The empty line is for the text cursor, which SilverBullet puts on the first
  -- line after the frontmatter: on the board's line it shows the board's source.
  -- object.createPage, so a page made meanwhile is not written over ]==]
  local ok, err = pcall(object.createPage, page, {}, "---\ntags: project\nstatus: " .. yamlWrite(status)
    .. "\n---\n\n${throughline.board()}\n\n## Tasks\n\n## Updates\n")
  if not ok then
    -- the only thing a Windows server says then is "Offline"
    local hint = not asks and string.find(name, "[:*?\"]")
      and ". A server on Windows cannot store : * ? or \" in a name" or ""
    return refuse("Could not create " .. page .. ": " .. tostring(err) .. hint)
  end
  if asks then editor.navigate(page) end
  return page
end

--[==[ tl.newTask with its text given: writes the task page in `state` (by
-- default the first planned one) without asking or saying anything. Returns
-- the page's name, or nil and why there is none; or the name and what is
-- missing, when the project page could not be written. ]==]
local function newTaskFrom(text, project, state)
  if type(text) ~= "string" then return nil, "Use throughline.newTask(text, project, state)" end
  text = trim(text)
  if tl.plainText(text) == "" then return nil, "Give the task some text first" end
  if string.find(text, "[\r\n]") then return nil, "The task's text is one line" end
  project = project or projectIn(tl.wordsOf(text))
  local why = project and projectProblem(project)
  if why then return nil, why end
  local names = {}
  for _, st in ipairs(tl.states()) do
    if not state and tl.categoryOf(st.state) == "planned" then state = st.state end
    table.insert(names, "\"" .. st.state .. "\"")
  end
  state = state or " "
  if not stateEntry(state) then
    return nil, "No state \"" .. tostring(state) .. "\". The states are " .. table.concat(names, ", ")
  end
  local ok, target, missing = pcall(createTask, text, state, project, true)
  if not ok then return nil, "Could not create the task: " .. tostring(target) end
  return target, missing
end

--[==[ Throughline: New task, from any page: asks for the text and the project,
-- and writes the task page without leaving the page you are on. The
-- picker lists the open page first when it is a project, then No project,
-- then the other projects. With `text` it asks nothing; see newTaskFrom. ]==]
function tl.newTask(text, project, state)
  if text ~= nil then return newTaskFrom(text, project, state) end
  local nobody = unattended("throughline.newTask(text, project, state)")
  if nobody then return nil, nobody end
  text = newTaskText(editor.prompt("New task", ""))
  if not text then return end
  local here = editor.getCurrentPage()
  local projects, first = {}, nil
  for _, p in ipairs(tl.projectList()) do
    if p.name == here then first = p.name else table.insert(projects, { name = p.name, page = p.name, icon = "folder" }) end
  end
  table.sort(projects, function(a, b) return a.name < b.name end)
  table.insert(projects, 1, { name = "No project", icon = "folder-x" })
  if first then table.insert(projects, 1, { name = first, page = first, icon = "folder" }) end
  local choice = pick("Project for " .. text, projects)
  if not choice then return end
  local ok, target = pcall(createTask, text, " ", choice.page)
  if not ok then return tl.failed(nil, "Could not create the task: " .. tostring(target)) end
  editor.flashNotification(named(tl.plainText(text)) .. " created")
end

--[==[ The demo's pages: four projects, one per status and health, with tasks
-- in every state, dates, a blocker, progress, subtasks and time. Task pages
-- first, project pages last, so a project page is written once its tasks
-- exist. Built from `now` and the folder settings when the command runs. ]==]
local function demoPages(now)
  local pf = tl.projectFolder()
  local folder = tl.taskFolder() .. "Demo/"
  local main = pf .. "Build Silverlineish"
  local projects = {
    { name = "Build Silverlineish", status = "active",
      intro = "A demo of Throughline in four projects: this one, Launch party, Garden shed and "
        .. "User guide (done, so the overview folds it away). Their tasks are in " .. folder
        .. ". Delete those pages and that folder when you are done.\n\n"
        .. "Try: drag a card to another column, click a card to open it, or click a task's icon in the list below.\n",
      updates = { { 0, "at-risk", "The icons wait for the font licence. Release may slip a week." },
                  { -7, "on-track", "Board, Focus and the overview work. Starting the rename." } },
      tasks = {
        { "pick-the-name", "- [x] Pick the new name",
          rest = "\n- naming workshop [[" .. main .. "]] [time: 1h30m] [date: " .. now .. "]\n" },
        { "rename-the-library", "- [DOING] Rename the library", " [due: " .. addDays(now, 2) .. "]",
          rest = "  - [x] Rename the commands\n  - [ ] Rename the settings\n  - [ ] Update the README\n"
            .. "\nThe first task on a task page is the task. Its subtasks set its progress. The rest of the page, like this note, is its notebook.\n" },
        { "check-the-font-licence", "- [WAITING] Check the font licence", " [due: " .. addDays(now, -1) .. "]" },
        { "draw-the-icons", "- [BLOCKED] Draw the new icons", " [blockedBy: [[" .. folder .. "check-the-font-licence]]]" },
        { "write-the-release-notes", "- [ ] Write the release notes", " [scheduled: " .. now .. "]" },
        { "dark-icons", "- [BACKLOG] Dark versions of the icons" },
        { "keep-the-old-name", "- [CANCELLED] Keep the old name as an alias" },
      } },
    { name = "Launch party", status = "active",
      updates = { { -2, "on-track", "Room booked, invitations going out." } },
      tasks = {
        { "send-the-invitations", "- [DOING] Send the invitations", " [due: " .. addDays(now, 5) .. "] [progress: 60]" },
        { "order-the-cake", "- [ ] Order the cake", " [scheduled: " .. addDays(now, 3) .. "]" },
      } },
    { name = "Garden shed", status = "paused",
      updates = { { -10, "off-track", "Paused: the timber is sold out until spring." } },
      tasks = {
        { "pour-the-foundation", "- [x] Pour the foundation" },
        { "order-the-timber", "- [WAITING] Order the timber" },
      } },
    { name = "User guide", status = "done",
      updates = { { -20, "on-track", "Published." } },
      tasks = {
        { "write-the-guide", "- [x] Write the first draft" },
        { "review-the-guide", "- [x] Get it reviewed" },
      } },
  }
  local pages, projectPages = {}, {}
  for _, pr in ipairs(projects) do
    local project = pf .. pr.name
    local list, ups = {}, {}
    for _, t in ipairs(pr.tasks) do
      local name = folder .. t[1]
      table.insert(pages, { name = name, text = TASK_PAGE_FRONTMATTER .. t[2] .. " [[" .. project .. "]]"
        .. (t[3] or "") .. "\n" .. (t.rest or "") })
      table.insert(list, "- [[" .. name .. "|" .. string.gsub(t[2], "^%- %[[^%]]*%] ", "") .. "]]")
    end
    for _, u in ipairs(pr.updates) do
      table.insert(ups, "### " .. addDays(now, u[1]) .. " [health: " .. u[2] .. "]\n" .. u[3] .. "\n")
    end
    table.insert(projectPages, { name = project, text = "---\ntags: project\nstatus: " .. pr.status .. "\n---\n"
      .. (pr.intro or "") .. "\n" -- the empty line as in tl.newProject
      .. "${throughline.board()}\n\n## Tasks\n\n" .. table.concat(list, "\n") .. "\n\n"
      .. "## Updates\n\n" .. table.concat(ups, "\n") })
  end
  for _, p in ipairs(projectPages) do table.insert(pages, p) end
  return pages, main
end

-- Throughline: Create demo project, and the button in the empty overview.
-- Writes nothing if any of its pages exists. Opens Build Silverlineish.
function tl.createDemoProject()
  local pages, project = demoPages(today())
  for _, p in ipairs(pages) do
    if pageExists(p.name) then
      editor.flashNotification(p.name .. " already exists", "error")
      return
    end
  end
  for _, p in ipairs(pages) do space.writePage(p.name, p.text) end
  editor.navigate(project)
end

command.define { name = "Throughline: New task", key = "Mod-. n", icon = "square-pen", requireMode = "rw", priority = 10, opensInput = true, run = function() throughline.newTask() end }
-- the same from the top bar, which phones show too
actionButton.define { icon = "square-pen", description = "New task", command = "Throughline: New task" }
command.define { name = "Throughline: New project", icon = "folder-plus", requireMode = "rw", opensInput = true, run = function() throughline.newProject() end }
command.define { name = "Throughline: Create demo project", icon = "flask-conical", requireMode = "rw", run = function() throughline.createDemoProject() end }
command.define { name = "Throughline: Post update", icon = "message-square", requireMode = "rw", opensInput = true, run = function() throughline.postUpdate() end }
command.define { name = "Throughline: Set project status", icon = "circle-dot", requireMode = "rw", opensInput = true, run = function() throughline.pickProjectStatus() end }

--[==[ -------------------------------------------------------------------------
-- Focus
--
-- Every open task in the space, sorted into fixed sections. The list is
-- SilverBullet's own tree widget: it draws the rows, folds the sections and
-- remembers the folds, moves through rows from the keyboard, and has the ⋯
-- menu. Around it Throughline puts the title, the filter bar and the look.
-- The tree always holds every open task; the filter bar only hides rows,
-- with a style sheet over the classes each row carries, so changing a filter
-- does not wait for the tree to load again.
--------------------------------------------------------------------------- ]==]

local focusSections = {
  { key = "overdue",  label = "Overdue" },
  { key = "doing",    label = "Doing" },
  { key = "today",    label = "Today" },
  { key = "held",     label = "On hold" },
  { key = "upcoming", label = "Upcoming" },
  { key = "later",    label = "Later",   folded = true },
  { key = "backlog",  label = "Backlog", folded = true },
}

local function earliest(a, b)
  if a and b then return a < b and a or b end
  return a or b
end

--[==[ The section a task belongs to. Dates come first, so a backlog task that is
-- due still shows up when it is due. Only a passed due date is overdue; a
-- scheduled date that has come means the task is ready to start, so it goes
-- to Today unless the task is already being worked on. `horizon` is the end
-- of Upcoming. ]==]
local function focusSection(t, now, horizon)
  local cat = tl.categoryOf(t.state)
  local due = t.due and tostring(t.due) or nil
  local sch = t.scheduled and tostring(t.scheduled) or nil
  if due and due < now then return "overdue" end
  if cat == "active" then return "doing" end
  if due == now or (sch and sch <= now) then return "today" end
  if cat == "held" then return "held" end
  local d = earliest(due, sch)
  if d and d <= horizon then return "upcoming" end
  if cat == "backlog" then return "backlog" end
  return "later"
end

-- The tasks on `page` with the states Throughline just wrote: `list`, those the index
-- has there, or a copy of it. Also the page's own task, on a task page.
function tl.shownTasks(page, list, folder)
  if string.sub(page, 1, #folder) ~= folder then return list, nil end
  local own = tl.ownTask(list)
  if not own or not tl.pending[page] or contains(list, own) then return list, own end
  local shown = {}
  for i, t in ipairs(list) do shown[i] = t.pos == own.pos and own or t end
  return shown, own
end

--[==[ Whether Focus shows task `t`, on a page of its own when `own` is that page's task:
-- open task-page sources, open tasks on other pages, and dated open subtasks on task
-- pages. Library pages are left out, and those deleted. ]==]
function tl.inFocus(t, own, folder)
  if isClosed(t) then return false end
  if own == t or string.sub(t.page, 1, #folder) ~= folder or t.due or t.scheduled then return true end
  local odd = t.written
  return odd ~= nil and (odd.due or odd.scheduled) ~= nil
end

-- the top-level folder of a page, "" for a page at the top level
local function folderOf(page)
  return string.match(page, "^([^/]+)/") or ""
end

--[==[ The date ranges a task falls in, as space-separated words for the "when"
-- filter: overdue (the due date has passed), today (due today, or scheduled
-- today or earlier), week, month, or undated.
-- `ends` holds the last day of the next 7 and 30 days, worked out once per
-- render: { week =, month = }. ]==]
local function whenTokens(t, now, ends)
  local d = t._date
  if not d then return "undated" end
  local tok = {}
  local due = t.due and tostring(t.due) or nil
  if due and due < now then table.insert(tok, "overdue")
  elseif d <= now then table.insert(tok, "today") end
  if d <= ends.week then table.insert(tok, "week") end
  if d <= ends.month then table.insert(tok, "month") end
  return table.concat(tok, " ")
end

-- SilverBullet's tags: #work, not #12, and without punctuation after them; #<two words>
local TAG = "#%d*[^%d%s!@#$%%^&*(),.?\":{}|<>\\][^%s!@#$%%^&*(),.?\":{}|<>\\]*"

-- A task's text without what the index leaves out of it: attributes, tags and
-- $anchors.
local function indexedText(text)
  local s = " " .. withoutAttrs(text)
  if string.find(s, "#", 1, true) then
    s = string.gsub(string.gsub(s, TAG, ""), "#<[^>\n]+>", "")
  end
  return (string.gsub(s, "%s%$[%w_%-]+", " "))
end

--[==[ A task's text for telling tasks apart, from a page or from the index, which
-- joins lines: as indexedText, with one space between words. A task that is
-- only links keeps those. ]==]
local function taskWords(text)
  local s = trim(string.gsub(indexedText(text), "[%s\\]+", " "))
  local plain = tl.plainText(s)
  return plain ~= "" and plain or s
end

--[==[ Whether the task whose text starts at `from` of `text` is the one the index
-- has as `name`, where the index's exact position leads: with all of `name`
-- in the paragraph there, however its lines are broken, and at least the
-- task's whole first line, which ends at `e`, in `name`. ]==]
local function sameTask(text, from, e, name)
  local function tight(s) return (string.gsub(indexedText(s), "[%s>\\]+", "")) end
  local want, line = tight(name), tight(string.sub(text, from, e))
  if want == "" or not startsWith(want, line) then return want == line end
  if want == line then return true end
  local stop = string.find(text, "\n[%s>]*\n", e + 1) or (#text + 1)
  return startsWith(tight(string.sub(text, from, stop - 1)), want)
end

--[==[ Keep the focus in Focus list `list`, an element. A picker that closes, a command that
-- ran, or a row that is gone gives it to the editor or to nothing, now or a moment
-- later, and the next keys would go into the page. It goes to the row of the task `row`
-- was for, else to the list. With `lost`, only when nothing has it, not the editor. ]==]
function tl.holdFocus(list, row, lost)
  local path = row and string.match(tostring(row.getAttribute("data-path") or ""), "\t.*$")
  local function hold()
    local at = js.window.document.activeElement
    if not list or not list.isConnected or tl.popover then return end
    if at and at ~= js.window.document.body and (lost or not at.matches(".cm-content")) then return end
    local to = path and list.querySelector(".tl-task" .. string.gsub(attrSelector("data-path", path), "=", "$=", 1))
    if not to or to.getClientRects().length == 0 then to = list end
    to.focus(js.tojs({ preventScroll = true }))
  end
  hold()
  js.window.setTimeout(hold, 400)
end

-- What tells a task from another with the same text: its state and its attributes.
function tl.twinPrint(state, text)
  local out = { state }
  for _, a in ipairs(attrsIn(text)) do table.insert(out, a.key .. "=" .. a.value) end
  return table.concat(out, "\t")
end

-- Where the task at `pos` stands among those with its text in `tasks`, those the index
-- has on its page: { nth =, prints = }, for tl.setTaskStateAt. nil when it is not there.
function tl.twinsOf(tasks, pos)
  local name
  for _, t in ipairs(tasks or {}) do if t.pos == pos then name = taskWords(t.name) end end
  if not name then return nil end
  local same, twins = {}, { prints = {} }
  for _, t in ipairs(tasks) do if taskWords(t.name) == name then table.insert(same, t) end end
  table.sort(same, function(a, b) return a.pos < b.pos end)
  for i, t in ipairs(same) do
    if t.pos == pos then twins.nth = i end
    twins.prints[i] = tl.twinPrint(t.state, t.text or "")
  end
  return twins
end

--[==[ Set the state of the task at `pos` on `page`, for tasks that are not a task
-- page's own. `name` is the task's text as the index has it. The position
-- comes from the index and goes stale once an earlier line on the page
-- changes length, so the task there must have that text; otherwise it is
-- looked up by its text, and must be the only one with it. Returns the state
-- it had, or nil and why nothing was written; with `expect`, writes only
-- while the task is in that state (an Undo). The edit and `undo` are as for
-- tl.setTaskPageState.
--
-- With `twins`, from tl.twinsOf, the position is not asked: the tasks on the page with
-- that text must be as many as the index has, and when there are several, in the same
-- states and with the same attributes. Then it is the one at the same place among them.
-- For an Undo, `twins.after` is what they are once this is written. ]==]
function tl.setTaskStateAt(page, pos, name, state, expect, undo, twins)
  return attempt(page, function()
    local text = tl.read(page)
    local want = taskWords(name or "")
    -- the task starting on the line at `st`: { at =, cur =, words = }, or nil;
    -- and where the next line starts
    local function taskAt(st)
      local nl = string.find(text, "\n", st, true) or (#text + 1)
      local e = nl - 1
      if string.sub(text, e, e) == "\r" then e = e - 1 end
      local line = string.sub(text, st, e)
      local p = taskMark(line, "[%s>]*")
      if not p then return nil, nl + 1 end
      return {
        at = st + #string.match(line, "^[%s>]*"),
        cur = stateIn(line),
        words = taskWords(string.sub(text, st + p, taskEndIn(text, st, e))),
        from = st + p, to = e,
      }, nl + 1
    end
    local at = math.min((pos or 0) + 1, #text + 1)
    local st = at
    while st > 1 and string.sub(text, st - 1, st - 1) ~= "\n" do st = st - 1 end
    -- the position itself may be after the markers of quotes and other items
    local task = string.find(string.sub(text, st, at - 1), "^[-*+>%s%d.)]*$") and taskAt(at)
    if not (task and sameTask(text, task.from, task.to, name or "")) then
      task = taskAt(st)
      if task and task.words ~= want then task = nil end
    end
    -- the tasks on the page with this text, not those in code
    local function alike()
      local pg, out = tl.readPage(text), {}
      for i, from in ipairs(pg.starts) do
        local other = pg.ls[i] and pg.kinds[i] ~= "code" and taskAt(from)
        if other and other.words == want then table.insert(out, other) end
      end
      return out
    end
    local function prints(list)
      local out = {}
      for i, o in ipairs(list) do out[i] = tl.twinPrint(o.cur, string.sub(text, o.from, taskEndIn(text, o.at, o.to))) end
      return out
    end
    if twins and want ~= "" then
      local all = alike()
      local same = #all == #twins.prints
      if same and #all > 1 then same = table.concat(prints(all), "\n") == table.concat(twins.prints, "\n") end
      if same then
        task = all[twins.nth]
      elseif #all > 0 or #twins.prints > 1 then
        return nil, "The tasks on " .. page .. " with that text have changed since. Nothing was changed."
      end
    end
    if not task and want ~= "" then
      local p = 1
      while p <= #text do
        local other, after = taskAt(p)
        if other and other.words == want then
          if task then return nil, "Several tasks on " .. page .. " have that text. Open the page to change one." end
          task = other
        end
        p = after
      end
    end
    if not task then return nil, "Could not find that task on " .. page end
    if expect and task.cur ~= expect then return nil, "That task has changed since. Nothing was changed." end
    local back = undo and tl.takeBack(text, task.at, undo)
    if back then
      tl.write(page, back)
      return task.cur
    end
    if undo and undo.repeated then return nil, "That task has changed since. Nothing was changed." end
    local edit = task.cur ~= state and writeState(page, task.at - 1, task.cur, state, text, undo and undo.dates) or nil
    if twins and not undo then
      text = tl.read(page)
      twins.after = { nth = twins.nth, prints = prints(alike()) }
    end
    return task.cur, edit
  end)
end

--[==[ The states the stylesheet has an icon for, as shownState names them. A
-- tree row carries its state as a class, tl-s-<state>, tl-s-other for any
-- state that is not in this list. ]==]
local ICON_STATES = { "todo", "done", "DOING", "WAITING", "BLOCKED", "CANCELLED", "BACKLOG" }

local function stateClass(state)
  local shown = shownState(state)
  return "tl-s-" .. (contains(ICON_STATES, shown) and shown or "other")
end

-- Show tree row `row` in `state`: its icon, and struck-through text once
-- closed. The row stays in its section until the tree loads again.
local function markRow(row, state)
  for _, s in ipairs(ICON_STATES) do row.classList.remove("tl-s-" .. s) end
  row.classList.remove("tl-s-other")
  row.classList.add(stateClass(state))
  if tl.isClosedState(state) then row.classList.add("tl-row-closed") else row.classList.remove("tl-row-closed") end
end

--[==[ A click on a Focus row's icon, or Change state in its ⋯ menu. `o` is the
-- task as focusRows describes it, `row` its element. A task page's task opens
-- the task panel, as a projection does. Any other task gets the state picker:
-- the state is written, the row updated in place, and a notification offers
-- to undo it when the task is on another page. `anchor` is what the panel
-- opens under; `keyboard`: focus goes to the panel, and back to the row. ]==]
function tl.pickRowState(o, row, anchor, keyboard, twins)
  local page, pos, title, text = o.page, o.pos, o.label, o.text or o.label
  if o.source then
    tl.openTaskPopover(page, anchor, keyboard)
    return
  end
  local list = row.closest(".tl-focus")
  local choice = pickState("State: " .. title, o.state)
  tl.holdFocus(list, row)
  if not choice then return end
  local state = choice.state
  local old, why = tl.setTaskStateAt(page, pos, text, state, nil, nil, twins)
  if not old then return tl.failed(row, why) end
  tl.clearFailed(row)
  local now = why and why.repeated and why.state or state
  markRow(row, now)
  tl.refreshStates()
  if old ~= state then
    tl.sayMoved(page, title, state, why, function()
      local back, err = tl.setTaskStateAt(page, pos, text, old, now, why, twins and twins.after)
      if not back then return tl.failed(nil, "Could not undo: " .. err) end
      if row.isConnected then markRow(row, old) end
      return true
    end)
  end
end

-- A filter is a table { project =, state =, when =, tag =, source = }. It is
-- stored as "key=value" lines.
local filterKeys = { "project", "state", "when", "tag", "source" }

local function encodeFilter(f)
  local parts = {}
  for _, k in ipairs(filterKeys) do table.insert(parts, k .. "=" .. (f[k] or "")) end
  return table.concat(parts, "\n")
end

local function decodeFilter(s)
  local f = {}
  for k, v in string.gmatch(s or "", "([%w]+)=([^\n]*)") do
    if v ~= "" then f[k] = v end
  end
  return f
end

--[==[ What the filter bar can match task `t` on, as a set of "key=value"
-- strings in the filter's own words. A task passes a filter when it has
-- every pair of the filter. `t` has the _project and _date tl.focus works
-- out; `folder` is the task folder, `now` and `ends` are as in whenTokens. ]==]
local function facetsOf(t, now, ends, folder)
  local top = folderOf(t.page)
  local out = {
    ["project=" .. (t._project or "none")] = true,
    ["state=s:" .. t.state] = true,
    ["state=c:" .. tl.categoryOf(t.state)] = true,
    ["source=" .. (startsWith(t.page, folder) and "task-pages" or "other-pages")] = true,
    ["source=" .. (top == "" and "/" or top)] = true,
  }
  for w in string.gmatch(whenTokens(t, now, ends), "%S+") do out["when=" .. w] = true end
  for _, tag in ipairs(t.tags or {}) do out["tag=" .. tag] = true end
  return out
end

--[==[ A class name for a facet: tl-f1, tl-f2, ... in the order they are first
-- seen, the same until the tab reloads. Names of projects and tags can hold
-- anything, so they are not made into class names themselves. ]==]
tl.facetClasses = tl.facetClasses or { n = 0, of = {} }
local function facetClass(facet)
  local c = tl.facetClasses
  if not c.of[facet] then
    c.n = c.n + 1
    c.of[facet] = "tl-f" .. c.n
  end
  return c.of[facet]
end

-- `tasks`, a list of { section =, facets = }, for filterCounts: how many there are, how
-- many per section, and the list.
local function facetIndex(tasks)
  local sections = {}
  for _, t in ipairs(tasks) do sections[t.section] = (sections[t.section] or 0) + 1 end
  return { total = #tasks, sections = sections, all = tasks }
end

-- What filter `f` leaves of the tasks in `index`: how many there are, and how
-- many per section, 0 for a section it empties.
local function filterCounts(index, f)
  local want = {}
  for _, k in ipairs(filterKeys) do
    if f[k] and f[k] ~= "" then table.insert(want, k .. "=" .. f[k]) end
  end
  if #want == 0 then return index.total, index.sections end
  local total, by = 0, {}
  for s in pairs(index.sections) do by[s] = 0 end
  local first = want[1]
  for _, t in ipairs(index.all) do
    local ok = t.facets[first]
    for i = 2, #want do
      if not ok then break end
      ok = t.facets[want[i]]
    end
    if ok then
      total = total + 1
      by[t.section] = by[t.section] + 1
    end
  end
  return total, by
end

--[==[ The style sheet that shows filter `f` in the Focus list `scope` (a
-- selector): it hides the rows without the filter's classes and the sections
-- left empty, and writes each section's count after its name. ]==]
local function filterCss(scope, f, by)
  local need, css = "", {}
  for _, k in ipairs(filterKeys) do
    if f[k] and f[k] ~= "" then need = need .. "." .. facetClass(k .. "=" .. f[k]) end
  end
  if need ~= "" then table.insert(css, scope .. " .tl-task:not(" .. need .. ") { display: none !important; }") end
  for _, s in ipairs(focusSections) do
    local n = by[s.key]
    if n == 0 then
      table.insert(css, scope .. " .sb-treeitem:has(> .tl-sec-" .. s.key .. ") { display: none !important; }")
    elseif n then
      table.insert(css, scope .. " .tl-sec-" .. s.key .. ' .sb-nav-primary::after { content: "' .. n .. '"; }')
    end
  end
  return table.concat(css, "\n")
end

-- Read the filter bar of Focus list `list` (see tl.focus) and show its rows
-- through it. `remember` saves the filter for this page in this browser.
local function applyFilter(list, remember)
  local f = {}
  local selects = list.root.querySelectorAll(".tl-filter")
  for i = 0, selects.length - 1 do
    local s = selects.item(i)
    local v = s.value
    if v ~= "" then
      f[s.getAttribute("data-key")] = v
      s.classList.add("tl-filter-on")
    else
      s.classList.remove("tl-filter-on")
    end
  end
  list.filter = f
  if remember then storeSet("throughline.focus:" .. list.key, encodeFilter(f)) end
  if not list.index then return end -- not loaded yet
  local shown, by = filterCounts(list.index, f)
  list.style.textContent = filterCss(list.scope, f, by)
  list.count.textContent = tostring(shown)
  if list.filterButton then
    local set = 0
    for _ in pairs(f) do set = set + 1 end
    list.filterButton.textContent = set > 0 and "Filter · " .. set or "Filter"
  end
  list.empty.textContent = list.total == 0 and "No open tasks. Write one on any page, - [ ] like this, or type /task."
    or "Nothing matches. Clear a filter, or enjoy the quiet."
  if shown == 0 then list.empty.classList.remove("tl-hide") else list.empty.classList.add("tl-hide") end
end

--[==[ Throughline: Filter Focus, the filter bar from the keyboard. Pick a Focus
-- list on screen, a filter, then one of that dropdown's own options; repeat
-- until Escape. It works the widget's own dropdowns and Reset button. ]==]
local FILTER_NAMES = { project = "Project", state = "State", when = "When", tag = "Tag", source = "Pages" }

local function focusRoot(key)
  local roots = js.window.document.querySelectorAll("#sb-main .tl-focus")
  for i = 0, roots.length - 1 do
    local r = roots.item(i)
    if r.getAttribute("data-key") == key then return r end
  end
end

function tl.filterFocus()
  local roots = js.window.document.querySelectorAll("#sb-main .tl-focus")
  if roots.length == 0 then
    editor.flashNotification("No Focus list on screen: scroll it into view first", "error")
    return
  end
  local key = roots.item(0).getAttribute("data-key")
  if roots.length > 1 then
    local rows = {}
    for i = 0, roots.length - 1 do
      local k = roots.item(i).getAttribute("data-key")
      table.insert(rows, k == tl.focusPanelKey and { name = "Focus panel", key = k } or { name = "Focus list " .. (i + 1), description = k, key = k })
    end
    local c = pick("Which Focus list?", rows)
    if not c then return end
    key = c.key
  end
  while true do
    -- the widget may have redrawn since the last round
    local root = focusRoot(key)
    if not root then return end
    local rows = {}
    local selects = root.querySelectorAll(".tl-filter")
    for i = 0, selects.length - 1 do
      local s = selects.item(i)
      local k = s.getAttribute("data-key")
      table.insert(rows, { name = FILTER_NAMES[k] or k, description = s.options.item(s.selectedIndex).textContent, key = k })
    end
    table.insert(rows, { name = "Reset", description = "back to this list's starting filter", key = "" })
    local f = pick("Filter Focus by (Escape when done)", rows)
    if not f then return end
    if f.key == "" then
      root.querySelector(".tl-reset").click()
    else
      local s = root.querySelector(".tl-filter" .. attrSelector("data-key", f.key))
      local opts = {}
      for i = 0, s.options.length - 1 do
        local o = s.options.item(i)
        local group = o.parentElement and o.parentElement.tagName == "OPTGROUP" and o.parentElement.getAttribute("label") or nil
        table.insert(opts, {
          name = o.textContent,
          description = (i == s.selectedIndex) and "current" or group,
          value = o.value,
        })
      end
      local v = pick(f.name, opts)
      if v then
        s.value = v.value
        s.dispatchEvent(js.new(js.window.Event, "change"))
      end
    end
  end
end

command.define { name = "Throughline: Filter Focus", icon = "list-filter", opensInput = true, run = function() throughline.filterFocus() end }

-- One filter dropdown of Focus list `list`. `options` holds { value, label }
-- entries or { group, options } groups; `value` is the current choice.
local function filterSelect(list, key, allLabel, options, value)
  local function option(o)
    return dom.option { value = o.value, selected = o.value == value and "selected" or nil, dom.text(o.label) }
  end
  local opts = { dom.option { value = "", dom.text(allLabel) } }
  for _, o in ipairs(options) do
    if o.group then
      local inner = {}
      for _, g in ipairs(o.options) do table.insert(inner, option(g)) end
      table.insert(opts, dom.optgroup { label = o.group, table.unpack(inner) })
    else
      table.insert(opts, option(o))
    end
  end
  return dom.select {
    class = value and value ~= "" and "tl-filter tl-filter-on" or "tl-filter",
    ["data-key"] = key,
    ["aria-label"] = "Filter by " .. string.lower(FILTER_NAMES[key] or key),
    onchange = function() applyFilter(list, true) end,
    table.unpack(opts),
  }
end

--[==[ The project a Focus row belongs to: the first project the task links to,
-- else the project page it sits on, else (for a subtask on a task page) the
-- project its task page's task links to. `projects` is a set of page names. ]==]
local function focusProjectOf(t, projects, own)
  for _, l in ipairs(t.links or {}) do
    if projects[l] then return l end
  end
  if projects[t.page] then return t.page end
  if own and own ~= t then
    for _, l in ipairs(own.links or {}) do
      if projects[l] then return l end
    end
  end
end

--[==[ The dropdowns of the filter bar. Their choices are built from what the list
-- actually contains (projects, tags and folders in use), plus the configured
-- open states. `inUse` holds sets of projects, tags and folders. What the
-- filter is set to, or starts from, is a choice even with no task there, and
-- also when Focus does not know it: dropped, it would leave every task on show. ]==]
local fillFilterBar
local function focusFilters(list, inUse)
  local current = list.filter
  local used = {}
  for what, set in pairs(inUse) do
    used[what] = {}
    for k in pairs(set) do used[what][k] = true end
  end
  for _, f in ipairs({ current, list.defaults }) do
    if f.project and f.project ~= "none" then used.projects[f.project] = true end
    if f.tag then used.tags[f.tag] = true end
    if f.source and f.source ~= "task-pages" and f.source ~= "other-pages" then
      used.folders[f.source == "/" and "" or f.source] = true
    end
  end
  local projectOpts = {}
  for _, name in ipairs(sortedKeys(used.projects)) do table.insert(projectOpts, { value = name, label = basename(name) }) end
  table.insert(projectOpts, { value = "none", label = "No project" })

  -- states and categories share one dropdown: values are "s:DOING" or "c:held"
  local stateOpts, catOpts, seenCat = {}, {}, {}
  for _, st in ipairs(tl.states()) do
    if not tl.isClosedState(st.state) then
      table.insert(stateOpts, { value = "s:" .. st.state, label = st.label })
      local c = tl.categoryOf(st.state)
      if not seenCat[c] then seenCat[c] = true; table.insert(catOpts, { value = "c:" .. c, label = categoryLabels[c] or c }) end
    end
  end

  local whenOpts = {
    { value = "overdue", label = "Overdue" },
    { value = "today", label = "Today" },
    { value = "week", label = "Next 7 days" },
    { value = "month", label = "Next 30 days" },
    { value = "undated", label = "No date" },
  }

  local function offer(opts, value, known, name)
    for _, o in ipairs(opts) do
      if o.value == value then return end
    end
    table.insert(opts, { value = value, label = known or name .. " (unknown)" })
  end
  for _, f in ipairs({ current, list.defaults }) do
    local kind, name = string.match(f.state or "", "^([sc]):(.*)$")
    if kind == "s" then offer(stateOpts, f.state, stateEntry(name) and tl.labelOf(name), name) end
    if kind == "c" then offer(catOpts, f.state, categoryLabels[name], name) end
    if f.when then offer(whenOpts, f.when, nil, f.when) end
  end

  local tagOpts = {}
  for _, tag in ipairs(sortedKeys(used.tags)) do table.insert(tagOpts, { value = tag, label = "#" .. tag }) end

  -- where a task lives: task pages or not, or a top-level folder ("/" is the
  -- top level itself)
  local folderOpts = {}
  for _, f in ipairs(sortedKeys(used.folders)) do
    table.insert(folderOpts, { value = f == "" and "/" or f, label = f == "" and "Top level" or (f .. "/") })
  end
  local sourceGroups = {
    { group = "Kind", options = {
      { value = "task-pages", label = "Task pages" },
      { value = "other-pages", label = "Other pages" },
    } },
    { group = "Folder", options = folderOpts },
  }

  return {
    filterSelect(list, "project", "All projects", projectOpts, current.project),
    filterSelect(list, "state", "All states", { { group = "State", options = stateOpts }, { group = "Category", options = catOpts } }, current.state),
    filterSelect(list, "when", "Any time", whenOpts, current.when),
    filterSelect(list, "tag", "All tags", tagOpts, current.tag),
    filterSelect(list, "source", "All pages", sourceGroups, current.source),
    dom.button {
      class = "tl-button tl-ghost tl-reset",
      onclick = function()
        list.filter = list.defaults
        fillFilterBar(list)
        applyFilter(list, false)
        storeSet("throughline.focus:" .. list.key, nil)
      end,
      "Reset",
    },
  }
end

-- Draw the filter bar of `list` for the tasks it has now.
fillFilterBar = function(list)
  list.bar.replaceChildren(table.unpack(focusFilters(list, list.used)))
end

-- Whether `inner`, the text between the ( ) after a [label], makes it a link.
local function isLinkTarget(inner)
  return string.find(inner, "^%s*<[^<>]*>%s*$") or string.find(inner, "^%s*[^%s<]%S*%s*$")
    or string.find(inner, "^%s*[^%s<]%S*%s+\"[^\"]*\"%s*$") or string.find(inner, "^%s*[^%s<]%S*%s+'[^']*'%s*$")
    or string.find(inner, "^%s*[^%s<]%S*%s+%([^()]*%)%s*$")
end

--[==[ Escape what SilverBullet's Markdown would drop or run instead of showing:
-- HTML tags, ${...}, [x] without a link after it, and unclosed backticks.
-- Code, links, <https://...> and what is already escaped stay as they are.
-- A space before code or a link gets a zero-width space after it: without it
-- SilverBullet moves the space into the code or link, where it shows. ]==]
local function escapeTitle(s)
  local out = ""
  local function add(piece)
    if string.sub(out, -1) == " " then out = out .. "\u{200B}" end
    out = out .. piece
  end
  while s ~= "" do
    local at = string.find(s, "[\\`<%[%]$]")
    local plain = at and string.sub(s, 1, at - 1) or s
    plain = string.gsub(plain, " (~~%S)", " \u{200B}%1")
    out = out .. string.gsub(plain, " (==%S)", " \u{200B}%1")
    if not at then break end
    s = string.sub(s, at)
    local c = string.sub(s, 1, 1)
    local used = 1 -- how much of s this round takes
    if c == "\\" then
      used = 2
      out = out .. string.sub(s, 1, 2)
    elseif c == "`" then
      local ticks = string.match(s, "^`+")
      local n = #ticks
      -- the closing run has as many backticks as the opening one
      local from, close = n + 1, nil
      while true do
        local a, b = string.find(s, "`+", from)
        if not a then break end
        if b - a + 1 == n then close = b; break end
        from = b + 1
      end
      used = close or n
      if close then add(string.sub(s, 1, close)) else out = out .. string.gsub(ticks, "`", "\\`") end
    elseif c == "<" then
      local link = string.match(s, "^<https?://[^%s<>]*>")
      used = link and #link or 1
      if link then add(link) else out = out .. "\\<" end
    elseif c == "[" then
      local label = string.match(s, "^%b[]")
      local target = label and string.match(string.sub(s, #label + 1), "^%b()")
      if target and string.find(label, "[^%[%]%s]") and isLinkTarget(string.sub(target, 2, -2)) then
        used = #label + #target
        add("[" .. escapeTitle(string.sub(label, 2, -2)) .. "]" .. target)
      else
        out = out .. "\\["
      end
    elseif c == "]" then
      out = out .. "\\]"
    else
      out = out .. (string.sub(s, 2, 2) == "{" and "\\$" or "$")
    end
    s = string.sub(s, used + 1)
  end
  return out
end

--[==[ The title of a task as Markdown for a Focus row, or nil when it has no
-- markup and the plain label will do. That is faster: SilverBullet parses
-- only the titles that get one. A title is one line of text, so what would
-- start a heading, list, quote, rule or code block is escaped; SilverBullet
-- leaves those marks, or the whole line, out.
-- `page`, where the task is, is what a relative link in it starts from. ]==]
local function titleMarkdown(title, page)
  if not string.find(title, "[%*_`~=%[<\\]") and not string.find(title, "://", 1, true) then return nil end
  local text = string.gsub(title, "^(%d+)([%.%)] )", "%1\\%2")
  if string.find(text, "^#+ ") or string.find(text, "^[%+%-%*] ") or string.find(text, "^>")
    or string.find(text, "^~~~") or string.find(text, "^[%*_%-][%*_%- ]*$") then
    text = "\\" .. text
  end
  return { text = escapeTitle(text), sourcePage = page, maxChars = 2000 }
end

-- The title of the task on `page` as an element, for a board card and the task
-- panel: drawn as SilverBullet draws a Focus row's.
function tl.titleElement(title, page)
  local md = titleMarkdown(title, page)
  if not md then return dom.text(title) end
  return markdown.renderToDom(widget.markdownSummary(md.text, md))
end

--[==[ Every open task as rows for SilverBullet's tree: a folder row per
-- section, and under it a row per task, its chips, and in `cls` the classes
-- for its state and for each thing it can be filtered on. The tree reads the
-- hierarchy from `name`, "<section>TAB<task>"; a task page's own task is
-- "p:<page>" there, so tl.syncWidgets can find its row. Every Focus list has
-- the same rows; what differs is the filter.
--
-- An entry is one task in Focus: { section =, key = (what it is sorted by), facets =,
-- row =, project =, blocker = (the page of the task that blocks it, which its chip tells
-- of), t = (the task), mates = (every task on its page, as tl.shownTasks has
-- them) }. `t` and `mates` are always of one moment, so that where `t` stands among tasks
-- with the same text can be told (tl.twinsOf). ]==]

-- What the entries of one drawing have in common.
function tl.focusFrom()
  local now = today()
  local projects = {}
  for _, p in ipairs(tl.projectList()) do projects[p.name] = true end
  return { now = now, horizon = addDays(now, tl.upcomingDays()), projects = projects, folder = tl.taskFolder(),
    ends = { week = addDays(now, 7), month = addDays(now, 30) }, looks = {}, dates = {} }
end

-- The facets of a task and the classes of its row. Many tasks have the same: they are
-- worked out once for each project, state, dates, folder and tags. `date` tells the dates.
function tl.lookOf(t, date, from)
  local top = string.match(t.page, "^([^/]+)/") or ""
  local id = (t._project or "") .. "\t" .. t.state .. "\t" .. date .. "\t" .. top
    .. (string.sub(t.page, 1, #from.folder) == from.folder and "\tt\t" or "\t\t")
  if t.tags and #t.tags > 0 then id = id .. table.concat(t.tags, "\t") end
  local look = from.looks[id]
  if not look then
    local facets = facetsOf(t, from.now, from.ends, from.folder)
    local cls = "tl-task " .. stateClass(t.state)
    for f in pairs(facets) do cls = cls .. " " .. facetClass(f) end
    look = { facets = facets, cls = cls }
    from.looks[id] = look
  end
  return look
end

-- Within a section: started work first, then by date, then by name, then by where it is.
-- As one text, which is compared at once.
local function sortKey(e)
  local t = e.t
  return (tl.categoryOf(t.state) == "active" and "0" or "1") .. (t._date or "9999") .. "\t" .. e.row.label
    .. "\t" .. t.page .. "\t" .. string.sub("0000000" .. t.pos, -8)
end

-- Add the entries for the tasks on `page` to `out`; `list` as the index has them.
function tl.addEntries(out, page, list, own, from)
  if string.sub(page, 1, 8) == "Library/" or tl.deleting[page] or tl.gonePages[page] then return end
  local now, folder = from.now, from.folder
  for _, t in ipairs(list) do
    if tl.inFocus(t, own, folder) then
      local isSource = own == t
      t._project = focusProjectOf(t, from.projects, own)
      t._date = earliest(t.due and tostring(t.due) or nil, t.scheduled and tostring(t.scheduled) or nil)
      local title = tl.titleText(t.name, page)
      local date = t._date and (t.due or "") .. "\t" .. (t.scheduled or "") or ""
      local look, chips = tl.lookOf(t, date, from), {}
      if t._project then
        table.insert(chips, { cssClass = "tl-chip tl-pchip", title = t._project, text = basename(t._project) })
      end
      -- a task page's own task needs no "where"; any other task names its page
      if not isSource then
        table.insert(chips, { cssClass = "tl-chip tl-src", title = "on " .. page, text = page })
      end
      if t.written then
        for _, c in ipairs(dateChips(t, now)) do table.insert(chips, c) end
      elseif t._date then
        local dates = from.dates[date]
        if not dates then
          dates = dateChips(t, now)
          from.dates[date] = dates
        end
        for _, c in ipairs(dates) do table.insert(chips, c) end
      end
      local again = t["repeat"] ~= nil and tl.repeatChip(t)
      if again then table.insert(chips, again) end
      local blocked = t.blockedBy ~= nil and blockedChip(t.blockedBy)
      if blocked then table.insert(chips, blocked) end
      local section = focusSection(t, now, from.horizon)
      -- not t.ref in the name: SilverBullet makes that the bare word for a task
      -- with a $word in it, so two tasks can share it
      local e = { section = section, facets = look.facets, project = t._project, blocker = blocked and tl.parentIn(t.blockedBy) or nil,
        t = t, mates = list, row = {
        name = section .. "\t" .. (isSource and "p:" .. page or page .. "@" .. t.pos),
        label = title, title = titleMarkdown(title, page), cls = look.cls, chips = chips,
        text = t.name, page = page, pos = t.pos, ref = tl.placeOf(t), state = t.state, source = isSource,
      } }
      e.key = sortKey(e)
      out[#out + 1] = e
    end
  end
end

--[==[ `data` with all that follows from data.sections, section -> its entries in order:
-- rows, byName (the task rows by `name`), entries (the same for the entries), all (every entry), index (for
-- filterCounts), used (for focusFilters) and choices (`used` as text, to see whether it
-- changed). ]==]
function tl.focusAssemble(data)
  local rows, byName, entries, all = {}, {}, {}, {}
  local projects, tags, folders = {}, {}, {}
  for _, s in ipairs(focusSections) do
    local list = data.sections[s.key]
    if #list > 0 then
      rows[#rows + 1] = { name = s.key, label = s.label, cls = "tl-sec tl-sec-" .. s.key, isFolder = true }
    end
    for _, e in ipairs(list) do
      local row = e.row
      rows[#rows + 1] = row
      byName[row.name] = row
      entries[row.name] = e
      all[#all + 1] = e
      if e.project then projects[e.project] = true end
      if e.t.tags then
        for _, tag in ipairs(e.t.tags) do tags[tag] = true end
      end
      folders[row.page] = true
    end
  end
  local used = { projects = projects, tags = tags, folders = {} }
  for page in pairs(folders) do used.folders[folderOf(page)] = true end
  local choices = {}
  for _, set in ipairs({ used.projects, used.tags, used.folders }) do
    table.insert(choices, table.concat(sortedKeys(set), "\n"))
  end
  data.rows, data.byName, data.entries, data.all, data.index = rows, byName, entries, all, facetIndex(all)
  data.used, data.choices = used, table.concat(choices, "\t")
  return data
end

function tl.setOf(...)
  local out = {}
  for _, set in ipairs({ ... }) do
    for k in pairs(set) do out[k] = true end
  end
  return out
end

--[==[ The whole list, made anew. Beside what tl.focusAssemble adds: from (focusFrom), tasks (page ->
-- every task on it, open or not, as tl.shownTasks has them), and what tl.focusPatch goes by:
-- turn and made (those of the index it is from), hidden (the pages being deleted) and
-- pending (the pages Throughline had just written). ]==]
local function focusData()
  tl.checkAllPending()
  local known = tl.indexed("task") -- before the projects: see tl.focusPatch
  local data = { turn = known.turn, made = known.made, tasks = {}, sections = {},
    hidden = tl.setOf(tl.deleting), pending = tl.setOf(tl.pending) }
  local from = tl.focusFrom()
  data.from = from
  local found, bySection, byKey = {}, {}, {}
  for _, page in ipairs(tl.pageNames(known)) do
    local list, own = tl.shownTasks(page, known.pages[page] or {}, from.folder)
    data.tasks[page] = list
    tl.addEntries(found, page, list, own, from)
  end
  for _, s in ipairs(focusSections) do bySection[s.key] = {} end
  for _, e in ipairs(found) do
    local keys = bySection[e.section]
    keys[#keys + 1] = e.key
    byKey[e.key] = e
  end
  for section, keys in pairs(bySection) do
    table.sort(keys)
    local list = {}
    for i, key in ipairs(keys) do list[i] = byKey[key] end
    data.sections[section] = list
  end
  return tl.focusAssemble(data)
end

-- What of a task a row is made from, its place on the page aside, as one text.
function tl.taskPrint(t)
  local out = { tostring(t.state), tostring(t.name), tostring(t.text), tostring(t.parent ~= nil), tostring(t.done) }
  for _, key in ipairs({ "due", "scheduled", "repeat", "blockedBy" }) do table.insert(out, tl.textOf(t[key]) or "") end
  for _, list in ipairs({ t.links or {}, t.tags or {} }) do table.insert(out, table.concat(list, "\n")) end
  return table.concat(out, "\t")
end

--[==[ `data`, from focusData, brought up to date with the pages that changed since: the cost
-- is that of those pages, not of the space. Returns `data` itself when no row looks
-- different: its rows only got their tasks' new places; else the list as focusData would
-- make it. nil when it has to be made anew: on another day, when a page became a project
-- or is none any more, when more than 50 pages changed, and when the index was asked for
-- everything again.
--
-- An entry of a page that changed is not altered but replaced: a list on screen can still
-- have the one before. ]==]
function tl.focusPatch(data)
  tl.checkAllPending()
  local from, turn = data.from, data.turn
  if from.now ~= today() or from.folder ~= tl.taskFolder() then return nil end
  -- The index first, and only then what changed and up to which turn: pages are indexed
  -- while it is read, and another call can have read those by the time this one is done.
  local known = tl.indexed("task")
  local upTo, changed = known.turn, tl.changedSince(turn, 50)
  local hidden, pending = tl.setOf(tl.deleting), tl.setOf(tl.pending)
  if not changed or known.made ~= data.made then return nil end
  if turn ~= upTo or #changed > 0 then
    local n, was = 0, 0
    for _, p in ipairs(tl.projectList()) do
      if not from.projects[p.name] then return nil end
      n = n + 1
    end
    for _ in pairs(from.projects) do was = was + 1 end
    if n ~= was then return nil end
  end
  local pages = tl.setOf(pending, data.pending)
  for _, page in ipairs(changed) do pages[page] = true end
  for page in pairs(tl.deleting) do if not data.hidden[page] then pages[page] = true end end
  for page in pairs(data.hidden) do if not tl.deleting[page] then pages[page] = true end end

  local differ, moved, ownOf, any = {}, {}, {}, false
  for page in pairs(pages) do
    local was = data.tasks[page] or {}
    local list, own = tl.shownTasks(page, known.pages[page] or {}, from.folder)
    local same = #was == #list and (data.hidden[page] or false) == (tl.deleting[page] or false)
    if same and was ~= list then
      for i, t in ipairs(was) do
        if tl.taskPrint(t) ~= tl.taskPrint(list[i]) then same = false; break end
      end
    end
    if not same then
      differ[page], ownOf[page], any = list, own or false, true
    elseif was ~= list then
      moved[page], any = { was = was, list = list }, true
    end
  end
  -- while this read, another call can have been faster
  if data.turn ~= turn then return tl.focusLast and tl.focusLast.turn >= data.turn and tl.focusLast or nil end
  if not any then
    data.turn, data.hidden, data.pending = upTo, hidden, pending
    return data
  end

  if next(moved) then
    for _, e in ipairs(data.all) do
      local m = moved[e.t.page]
      if m then
        for i, t in ipairs(m.was) do
          if t == e.t then
            local now = m.list[i]
            now._project, now._date = t._project, t._date
            e.t, e.mates = now, m.list
            e.row.pos, e.row.ref = now.pos, tl.placeOf(now)
            e.key = sortKey(e)
            break
          end
        end
      end
    end
    for page, m in pairs(moved) do data.tasks[page] = m.list end
  end
  if not next(differ) then
    data.turn, data.hidden, data.pending = upTo, hidden, pending
    return data
  end

  -- what another page's task blocks shows its title and whether it is done
  for _, e in ipairs(data.all) do
    local page = e.row.page
    if e.blocker and differ[e.blocker] and not differ[page] then
      local list, own = tl.shownTasks(page, known.pages[page] or {}, from.folder)
      differ[page], ownOf[page] = list, own or false
    end
  end

  local new = { from = from, turn = upTo, made = known.made, tasks = {}, sections = {}, hidden = hidden, pending = pending }
  for page, list in pairs(data.tasks) do new.tasks[page] = list end
  local added, touched = {}, {}
  for page, list in pairs(differ) do
    new.tasks[page] = list
    tl.addEntries(added, page, list, ownOf[page] or nil, from)
  end
  for _, e in ipairs(data.all) do
    if differ[e.row.page] then touched[e.section] = true end
  end
  for _, e in ipairs(added) do touched[e.section] = true end
  table.sort(added, function(a, b) return a.key < b.key end)
  for _, s in ipairs(focusSections) do
    local list = data.sections[s.key]
    if touched[s.key] then
      local coming, at, merged = {}, 1, {}
      for _, e in ipairs(added) do if e.section == s.key then coming[#coming + 1] = e end end
      for _, e in ipairs(list) do
        if not differ[e.row.page] then
          while coming[at] and coming[at].key < e.key do
            merged[#merged + 1] = coming[at]
            at = at + 1
          end
          merged[#merged + 1] = e
        end
      end
      for i = at, #coming do merged[#merged + 1] = coming[i] end
      list = merged
    end
    new.sections[s.key] = list
  end
  return tl.focusAssemble(new)
end

-- The list as it is now: the last one, brought up to date, or a new one. `data` when the
-- caller has it from tl.focusPatch.
tl.focusLast = nil -- one made before Throughline was loaded again is no use
function tl.focusNow(data)
  data = data or tl.focusLast and tl.focusPatch(tl.focusLast) or focusData()
  if not tl.focusLast or data.turn >= tl.focusLast.turn then tl.focusLast = data end
  return data
end

--[==[ How tall each Focus list last was: `box`, the element SilverBullet puts the
-- list in, and `tree`, the rows. They keep the list's place while it loads, so
-- the page under it does not move. Kept in the browser, for the next time the
-- page is loaded. ]==]
tl.focusHeights = tl.focusHeights or {}
local heights = { store = "throughline.focusHeight:" }

-- A list has a height for each page it is seen on: embedded in the page `host`
-- it is not as wide as on `on`, the page it is written on.
function heights.key(host, on, id)
  return host .. (on ~= host and ">" .. on or "") .. "#" .. (id or "")
end

-- called when the tree changes size: rows came, a section was folded, the
-- window is narrower
function heights.remember(list)
  if list.measuring or list.phrase ~= "" then return end
  list.measuring = true
  js.window.setTimeout(function()
    list.measuring = false
    if list.phrase ~= "" then return end -- what the find box leaves
    if not list.tree.isConnected or not list.tree.querySelector(".sb-tree") then return end
    -- embedded, it has no element of its own: the one round it is the embed's
    local box = list.root.closest(".sb-lua-directive-block:has(> div > .content > .sb-inline-view)")
    if box then box.classList.remove("tl-focus-box") end -- drawn; see heights.hold
    local now = { tree = list.tree.offsetHeight, box = box and box.offsetHeight or 0 }
    local last = tl.focusHeights[list.heightKey]
    if last and last.tree == now.tree and last.box == now.box then return end
    tl.focusHeights[list.heightKey] = now
    storeSet(heights.store .. list.heightKey, now)
  end, 500)
end

-- no rows, no tree: the list is as short as it looks
function heights.forget(list)
  if not list.heightKey or not list.tree then return end -- the panel, or not drawn yet
  list.tree.style.removeProperty("--tl-tree-height")
  local box = list.root.closest(".tl-focus-box")
  if box then box.classList.remove("tl-focus-box") end
  if tl.focusHeights[list.heightKey] then
    tl.focusHeights[list.heightKey] = nil
    storeSet(heights.store .. list.heightKey, nil)
  end
end

--[==[ SilverBullet keeps the place of a widget that is loading, but gives it up
-- when it calls a content widget's function: until that has built the list, the
-- element is empty and the page under it jumps up. So as soon as such an
-- element is there (see tl.onEditorChange) it gets the height its list last
-- had. Nothing in it tells whose it is; the page's text at its place does. ]==]
function heights.hold()
  local waiting = js.window.document.querySelectorAll("#sb-main .cm-line .sb-lua-directive-block:not(.tl-focus-box):has(> div > .content > .sb-inline-view:empty)")
  local page = waiting.length > 0 and js.window.client.currentName()
  for i = 0, waiting.length - 1 do
    local box, view = waiting.item(i), js.window.client.editorView
    local from = view.posAtDOM(box)
    local source = string.match(view.state.sliceDoc(from, from + 300), "^%${%s*throughline%.focus([^}]*)")
    local id = source and string.match(source, "[%s{,]id%s*=%s*[\"']([^\"']*)")
    local height = source and tl.focusHeights[heights.key(page, page, id)]
    if height and height.box > 0 then
      box.style.setProperty("--tl-focus-height", height.box .. "px")
      box.classList.add("tl-focus-box")
    end
  end
end

--[==[ What of `data`, from focusData, has every word of `phrase` in its title, for the
-- find box: rows, byName and index as there. The sections have other names than in the
-- whole list, so that those folded there are open here. ]==]
function tl.findInFocus(data, phrase)
  local words = {}
  for w in string.gmatch(string.lower(phrase), "%S+") do table.insert(words, w) end
  local found, inSection = {}, {}
  for _, t in ipairs(data.all) do
    local title, all = string.lower(t.row.label), true
    for _, w in ipairs(words) do all = all and string.find(title, w, 1, true) ~= nil end
    if all then
      table.insert(found, t)
      inSection[t.section] = inSection[t.section] or {}
      table.insert(inSection[t.section], t.row)
    end
  end
  local function renamed(row)
    local copy = {}
    for k, v in pairs(row) do copy[k] = v end
    copy.name = "find:" .. row.name
    return copy
  end
  local rows, byName = {}, {}
  for _, row in ipairs(data.rows) do
    if row.isFolder and inSection[row.name] then
      table.insert(rows, renamed(row))
      for _, r in ipairs(inSection[row.name]) do
        local copy = renamed(r)
        table.insert(rows, copy)
        byName[copy.name] = copy
      end
    end
  end
  return { rows = rows, byName = byName, index = facetIndex(found) }
end

--[==[ The rows for the tree of Focus list `list`; SilverBullet asks for them when the list
-- appears, again when the tasks they were made from change, and when the text in the find
-- box, `phrase`, does: those rows come from the ones the list has. A list that appears
-- starts with the rows of the last one, on this page or another, brought up to date. When
-- they have to be made anew it shows them as they are and asks to be loaded again, which
-- SilverBullet does about half a second later.
--
-- The panel's rows read nothing here, so SilverBullet does not ask for them again:
-- tl.loadPanel has them made and asks for it. The first time they are made here, by an
-- event's listener: what that reads does not count. ]==]
event.listen { name = "throughline:focusNow", run = function() tl.focusNow() end }
local function focusRows(list, phrase)
  list.asked = nil
  phrase = trim(phrase or "")
  local data = tl.focusLast
  if not list.heightKey then
    if not data then
      event.dispatch("throughline:focusNow")
      data = tl.focusLast
    end
    if not data then return {} end
  elseif list.data and phrase ~= list.phrase and phrase ~= "" then
    index.tasks() -- SilverBullet asks again only when something changes that was read the last time
    data = list.data
  else
    index.tasks()
    local now = data and tl.focusPatch(data)
    if data and not now and not list.data and not list.reload then
      list.reload = true
      event.dispatch(list.refresh)
    else
      list.reload = nil
      data = tl.focusNow(now)
      tl.projectsDrawn = data.from.projects
    end
  end
  if data == list.data and phrase == list.phrase then return list.shown.rows end
  if data ~= list.data then list.before = list.data end -- the tree has its rows a moment longer
  list.data, list.phrase, list.total = data, phrase, data.index.total
  local shown = phrase ~= "" and tl.findInFocus(data, phrase) or data
  list.shown, list.rows, list.index, list.used = shown, shown.byName, shown.index, data.used

  -- the bar is drawn again only when its choices changed, and not while one
  -- of its dropdowns is in use
  if data.choices ~= list.choices and not list.bar.contains(js.window.document.activeElement) then
    list.choices = data.choices
    fillFilterBar(list)
  end
  applyFilter(list, false)

  if #data.rows == 0 then heights.forget(list) end
  return shown.rows
end

--[==[ Later and Backlog start folded. The tree has no option for that: with
-- expandAll everything starts open and the sections the user folded are kept
-- in SilverBullet's datastore. So the first time a list is shown, those two
-- are put there. Should SilverBullet keep them elsewhere one day, they start
-- open, nothing worse. ]==]
local function foldByDefault(host, stateKey)
  local where = { "navigator", "inline", host, stateKey, "collapsed" }
  pcall(function()
    if datastore.get(where) ~= nil then return end
    local folded = {}
    for _, s in ipairs(focusSections) do
      if s.folded then table.insert(folded, s.key) end
    end
    datastore.set(where, folded)
  end)
end

-- Where to navigate to for task `t`. Not t.ref: that is the bare word for a task with a
-- $word in it, and opens a page of that name.
function tl.placeOf(t) return t.page .. "@" .. t.pos end

-- The same for Focus entry `e`, from the index as it is now: lines may have moved since
-- its row was made.
function tl.placeNow(e)
  local twins, now = tl.twinsOf(e.mates, e.t.pos), {}
  for _, t in ipairs(tl.indexed("task").pages[e.t.page] or {}) do
    if t.name == e.t.name then table.insert(now, t) end
  end
  return tl.placeOf(twins and #now == #twins.prints and now[twins.nth] or e.t)
end

--[==[ Every task for Throughline: Find task, as rows for the picker: what is being worked on,
-- planned or on hold, backlog, done, cancelled; in each by due date, then title, and
-- the closed ones by the day they were closed, the last one first. Task pages, tasks on
-- other pages and subtasks; not Library pages.
--
-- The rows of a page are kept for the next time, until its tasks change. ]==]
tl.foundOn = {}
function tl.findRows()
  tl.checkAllPending()
  local known, from = tl.indexed("task"), tl.focusFrom()
  local now, rank = from.now, { active = 1, planned = 2, held = 2, backlog = 3, done = 4, cancelled = 5 }
  local id = now .. "\n" .. from.folder .. "\n" .. table.concat(sortedKeys(from.projects), "\n")
  if tl.foundOn.id ~= id then tl.foundOn = { id = id, pages = {} } end
  local kept, groups = tl.foundOn.pages, {}
  for _, page in ipairs(tl.pageNames(known)) do
    if string.sub(page, 1, 8) ~= "Library/" and not tl.deleting[page] and not tl.gonePages[page] then
      local list, own = tl.shownTasks(page, known.pages[page] or {}, from.folder)
      local on = kept[page]
      if not on or on.list ~= list then
        on = { list = list, found = {} }
        for _, t in ipairs(list) do
          local closed, project, chips = isClosed(t), focusProjectOf(t, from.projects, own), {}
          if project then table.insert(chips, { cssClass = "tl-chip", title = project, text = basename(project) }) end
          if own ~= t then table.insert(chips, { cssClass = "tl-chip", title = "on " .. page, text = page }) end
          if closed then
            table.insert(chips, tl.closedChip(t))
          elseif t.due or t.written then
            for _, c in ipairs(dateChips(t, now)) do
              if string.find(c.cssClass, "tl-d-due", 1, true) then
                c.text = "Due " .. (c.text == "Today" and "today" or c.text)
                table.insert(chips, c)
              end
            end
          end
          local row = {
            name = tl.titleText(t.name, page), project = project and basename(project) or "", chips = chips,
            icon = tl.stateIcon(t.state), closed = closed, open = not closed, at = own == t and page or tl.placeOf(t),
          }
          table.insert(on.found, { row = row, rank = rank[tl.taskCategory(t)] or 2, date = closed and tl.closedOn(t) or t.due or closed and "" or "9999",
            key = row.name .. "\t" .. row.at })
        end
        kept[page] = on
      end
      for _, f in ipairs(on.found) do
        local group = groups[f.rank]
        if not group then group = {}; groups[f.rank] = group end
        local day = group[f.date]
        if not day then day = { keys = {}, of = {} }; group[f.date] = day end
        day.keys[#day.keys + 1] = f.key
        day.of[f.key] = f.row
      end
    end
  end
  local rows = {}
  for r = 1, 5 do
    local group = groups[r] or {}
    local days = sortedKeys(group)
    for i = 1, #days do
      local day = group[days[r >= 4 and #days + 1 - i or i]]
      table.sort(day.keys)
      for _, key in ipairs(day.keys) do rows[#rows + 1] = day.of[key] end
    end
  end
  return rows
end

-- Throughline: Find task. The picker reads the tasks once, when it opens. While you
-- type, SilverBullet puts the best match first.
function tl.findTask()
  local nobody = unattended("a query on index.tasks()")
  if nobody then return nil, nobody end
  local rows = tl.findRows()
  if #rows == 0 then
    editor.flashNotification("No tasks yet")
    return
  end
  local choice = view.pick {
    title = "Find task",
    placeholder = "Title or project",
    source = function() return rows end,
    filter = { fields = { name = 1, project = 0.5 } },
    segments = {
      { label = "All", default = true },
      { label = "Open", where = function(o) return o.open end },
      { label = "Closed", where = function(o) return o.closed end },
    },
    presentation = { row = {
      primary = "name",
      icon = function(o) return o.icon end,
      cssClass = function(o) return o.closed and "tl-find tl-find-closed" or "tl-find" end,
      decorations = function(o) return o.chips end,
    } },
  }
  if choice then editor.navigate(choice.at) end
end
command.define { name = "Throughline: Find task", key = "Mod-. f", icon = "search", opensInput = true, run = function() throughline.findTask() end }

-- Keys in the find box: down goes to the rows, Enter opens the first task found, once
-- the rows are those for what is typed.
function tl.findKey(list, e)
  if e.isComposing or not e.target.matches(".sb-nav-input") or e.key ~= "Enter" and e.key ~= "ArrowDown" then return end
  e.preventDefault()
  e.stopPropagation()
  local enter, typed = e.key == "Enter", trim(e.target.value)
  if enter and typed == "" then return end
  local function go(tries)
    if list.phrase ~= typed or list.root.querySelector('[aria-busy="true"]') then
      if tries > 0 then js.window.setTimeout(function() go(tries - 1) end, 50) end
      return
    end
    local rows = list.root.querySelectorAll(enter and ".tl-task" or ".sb-nav-row")
    for i = 0, rows.length - 1 do
      if rows.item(i).offsetParent then
        if enter then rows.item(i).click() else rows.item(i).focus() end
        return
      end
    end
  end
  go(40)
end

--[==[ The frame of a Focus list: title, filter bar, and the tree. Only the tree
-- reads the index, so when tasks change SilverBullet updates its rows and
-- leaves the rest alone. `opts` as for tl.focus; `this` is the page that
-- project = "this" stands for, else false. `heightKey` is nil in the Focus panel. ]==]
local function focusFrame(opts, this, heightKey)
  local host, panel = editor.getCurrentPage(), heightKey == nil

  -- the starting filter, in the filter bar's own encoding
  local defaults = {}
  if opts.project then defaults.project = this or opts.project end
  if opts.state then defaults.state = "s:" .. opts.state end
  if opts.category then defaults.state = "c:" .. opts.category end
  if opts.when then defaults.when = opts.when end
  if opts.tag then defaults.tag = opts.tag end
  if opts.source then defaults.source = opts.source end
  -- the lists of two projects embedded in one page each keep their own filter
  local key = panel and tl.focusPanelKey or (this or host) .. "#" .. (opts.id or "")
  local remembered = storeGet("throughline.focus:" .. key)

  -- a number of its own; kept, as another list can be built while this one waits
  local n = (tl.focusSeq or 0) + 1
  tl.focusSeq = n
  local list = {
    key = key,
    heightKey = heightKey,
    scope = '.tl-focus[data-n="' .. n .. '"]',
    defaults = defaults,
    filter = remembered and decodeFilter(remembered) or defaults,
    refresh = "throughline:focus:" .. n, -- the event that loads the rows again
    count = dom.span { class = "tl-ptoolbar-count" },
    bar = dom.div { class = "tl-filterbar" },
    empty = dom.div { class = "tl-focus-empty tl-hide" },
    filterButton = panel and tl.panelFilterButton() or nil,
    style = dom.style {},
  }

  -- before the tree, which can ask for its rows, that fill the rest, at once
  list.root = dom.div {
    -- sb-lua-view: SilverBullet's own styles for a tree on a page
    class = panel and "tl-focus tl-focus-panel sb-lua-view" .. (storeGet(tl.panelStore .. "filters") and " tl-filters-open" or "")
      or "tl-focus sb-lua-view",
    tabindex = "-1",
    ["data-key"] = key,
    ["data-n"] = tostring(n),
    list.style,
    dom.div { class = "tl-ftoolbar", dom.span { class = "tl-ptoolbar-title", dom.text(panel and "Open tasks" or "Focus") }, list.count, list.filterButton },
    list.bar,
    list.empty,
  }

  -- the element of the row for `o`, one of focusRows' rows
  local function rowOf(o) return list.root.querySelector(".tl-task" .. attrSelector("data-path", o.name)) end
  -- the entry of `o`: the tree has copies of the rows, which are not told when lines
  -- on a page move, nor are those the find box made
  local function live(o)
    local name = string.gsub(o.name, "^find:", "")
    for _, data in ipairs({ list.data, list.before or list.data }) do
      local e = data.entries[name]
      if e and e.row.text == o.text then return e end
    end
  end
  local function pickState(o, row, anchor, keyboard)
    local e = live(o)
    tl.pickRowState(e and e.row or o, row, anchor, keyboard, e and tl.twinsOf(e.mates, e.t.pos))
  end
  local function openRow(o)
    local e = live(o)
    local body = panel and list.root.closest(".sb-nav-body")
    local top = body and body.scrollTop or 0
    editor.navigate(o.source and o.page or e and tl.placeNow(e) or tl.placeOf(o))
    if panel then tl.leavePanel(list, top) end
  end
  local stateKey = panel and "throughline.focus-panel" or "throughline.focus" .. (opts.id and ":" .. opts.id or "")
  if panel then tl.keepPanelFolds(host, stateKey) end
  foldByDefault(host, stateKey)
  list.tree = markdown.renderToDom(widget.new {
    stateKey = stateKey,
    source = function(ctx) return focusRows(list, ctx and ctx.phrase) end,
    -- the find box above the list: the source has the text in it
    search = "source",
    filter = { inline = true },
    placeholder = "Find in Focus…",
    refreshOn = panel and { list.refresh } or { list.refresh, "throughline:page-gone" }, -- no nil in it: SilverBullet fails on one
    presentation = {
      mode = "tree",
      expandAll = true,
      foldersFirst = false,
      hierarchy = { field = "name", separator = "\t" },
      -- the icon is drawn by the stylesheet, from the row's state class
      row = { label = "label", summary = "title", cssClass = "cls", icon = "", decorations = function(o) return o.chips end },
    },
    -- a task page opens at the top; any other task at its line
    onSelect = function(o)
      if o.isFolder then
        list.root.querySelector(".tl-sec-" .. string.gsub(o.name, "^find:", "") .. " .sb-nav-chevron").click()
      else
        openRow(o)
      end
    end,
    actions = {
      {
        label = "Change state…",
        requireMode = "rw",
        when = function(o) return not o.isFolder end,
        run = function(o)
          local row = rowOf(o)
          if row then pickState(o, row, row, true) end
        end,
      },
      {
        label = "Open",
        when = function(o) return not o.isFolder end,
        run = openRow,
      },
    },
  })

  if not panel then
    local height = tl.focusHeights[heightKey]
    if height then list.tree.style.setProperty("--tl-tree-height", height.tree .. "px") end
    js.new(js.window.ResizeObserver, function() heights.remember(list) end).observe(list.tree)
  end

  list.root.appendChild(list.tree)
  if panel then
    tl.panelList = list
    -- when another page opens, SilverBullet draws the panel again and takes down every
    -- tree with this mark in it, also when it is the same one
    list.tree.removeAttribute("data-sb-disposable")
  end
  -- A press on a row's icon changes the state instead of opening the task.
  -- The tree has one click for the whole row, so this looks first.
  list.root.addEventListener("click", function(e)
    local icon = e.target.closest(".tl-task > .sb-nav-icon")
    if not icon then return end
    e.stopPropagation()
    local row = icon.parentElement
    local o = list.rows[row.getAttribute("data-path")]
    if o then pickState(o, row, icon) end
  end, true)
  -- In a panel SilverBullet gives the keys the tree leaves to the editor: Tab would indent
  -- a line of the page. tl.passKey has seen to the shortcuts.
  if panel then
    list.root.addEventListener("keydown", function(e)
      if e.key ~= "Escape" then e.stopPropagation() end
    end)
  end
  list.root.addEventListener("keydown", function(e) tl.findKey(list, e) end, true)
  -- Enter on a link in a title follows the link; the tree would open the task
  list.root.addEventListener("keydown", function(e)
    if e.key == "Enter" and e.target.closest(".tl-task a[href]") then e.stopPropagation() end
  end, true)
  -- Tooltips the tree has no option for, set when the pointer gets there:
  -- the state on the icon, and the whole title of a shortened row.
  list.root.addEventListener("mouseover", function(e)
    local el = e.target.closest(".tl-task > :is(.sb-nav-icon, .sb-nav-primary)")
    local o = el and list.rows[el.parentElement.getAttribute("data-path")]
    if not o then return end
    if el.classList.contains("sb-nav-icon") then
      el.title = tl.labelOf(o.state) .. ". Click to change"
    else
      el.title = el.scrollWidth > el.clientWidth and o.label or ""
    end
  end)
  return list.root
end

--[==[ ${throughline.focus()}, or with a starting filter for this placement:
-- ${throughline.focus { project = "Projects/Website", when = "week" }}
-- Keys: project (a page, "this" for the page it is on, or "none"), state (a
-- state like "DOING"), category (e.g. "held"), when (overdue, today, week,
-- month, undated), tag, source (a top-level folder, "/", "task-pages" or
-- "other-pages"), and id, to tell apart two lists on one page. The filter
-- bar starts from these, or from what it was last set to in this browser.
--
-- The result is a content widget: SilverBullet runs the function each time the
-- list comes on screen. A plain element would not do, since SilverBullet
-- keeps it when the list scrolls out of view but takes the tree in it down. ]==]
function tl.focus(opts)
  local given = type(opts) == "table" and opts or { project = opts }
  opts = {}
  for _, k in ipairs({ "project", "state", "category", "when", "tag", "source", "id" }) do opts[k] = tl.option(given[k]) end
  -- asked now: when the function runs, only the open page is known
  local on, host = widgetPage(), editor.getCurrentPage()
  local this = opts.project == "this" and on
  -- read here, so that it is at hand when the list has to keep its place
  local heightKey = heights.key(host, on, opts.id)
  tl.focusHeights[heightKey] = tl.focusHeights[heightKey] or storeGet(heights.store .. heightKey)
  return widget.new { content = function() return focusFrame(opts, this, heightKey) end }
end

--[==[ The Focus panel: the same list beside the page, whichever page is open, in a panel of
-- SilverBullet's, which keeps where it is docked, how wide it is and whether it is open.
-- Its filter, folds and open filter bar are the same on every page. A panel that covers
-- the page, as on a phone, closes when a row is opened.
--
-- The list is made once and stays for as long as the browser tab does. ]==]
tl.focusPanelKey = "#panel" -- no page has a # in its name
tl.panelStore = "throughline.focusPanel:"
tl.panelList = nil -- one made before Throughline was loaded again is no use

function tl.panelFilterButton()
  return dom.button {
    class = "tl-button tl-ghost tl-filter-button",
    ["aria-expanded"] = storeGet(tl.panelStore .. "filters") and "true" or "false",
    onclick = function(e)
      local button = e.target.closest("button")
      local open = button.closest(".tl-focus").classList.toggle("tl-filters-open")
      button.setAttribute("aria-expanded", open and "true" or "false")
      storeSet(tl.panelStore .. "filters", open and true or nil)
    end,
    "Filter",
  }
end

-- The tree keeps the folded sections by page; the panel's go along to page `host`.
function tl.keepPanelFolds(host, stateKey)
  local last = storeGet(tl.panelStore .. "page")
  if last == host then return end
  pcall(function()
    local function where(page) return { "navigator", "inline", page, stateKey, "collapsed" } end
    local folded = last and datastore.get(where(last))
    if folded then
      datastore.set(where(host), folded)
      datastore.delete(where(last))
    end
    storeSet(tl.panelStore .. "page", host)
  end)
end

--[==[ A row of `list` in the panel was opened. When the panel covers the page, close it. Else
-- it stays where it was scrolled to, `top`: SilverBullet puts the list in anew for the
-- other page, within a moment. ]==]
function tl.leavePanel(list, top)
  local function keep(tries)
    local body = list.root.closest(".sb-nav-body")
    if body and body.scrollTop == 0 then body.scrollTop = top end
    if tries > 0 then js.window.setTimeout(function() keep(tries - 1) end, 100) end
  end
  if top > 0 then keep(6) end
  local nav = list.root.closest(".sb-nav-root")
  local close = nav and nav.querySelector(".sb-nav-close")
  if not close then return end
  local box, w = nav.getBoundingClientRect(), js.window
  if box.width > w.innerWidth * 0.8 and box.height > w.innerHeight * 0.6 then close.click() end
end

--[==[ The panel of `list` is on screen; false when it is not yet. SilverBullet gives the focus
-- to a hidden field in the panel's title bar, where arrows and Tab go nowhere useful. It
-- goes to the find box, except on a touch screen, where that opens the keyboard. ]==]
function tl.mountPanel(list)
  if not list.root.isConnected or not list.root.querySelector(".sb-nav-input") then return false end
  local nav = list.root.closest(".sb-nav-root")
  if not nav then return true end -- at the top of the page
  local function toFind(el)
    local box = nav.querySelector(".tl-focus-panel .sb-nav-input")
    if box and el.matches("input") and not el.closest(".tl-focus") and not js.window.matchMedia("(pointer: coarse)").matches then
      box.focus()
    end
  end
  if nav.getAttribute("data-tl-panel") ~= "1" then
    nav.setAttribute("data-tl-panel", "1")
    nav.addEventListener("focusin", function(e)
      if not (e.relatedTarget and nav.contains(e.relatedTarget)) then toFind(e.target) end -- not on Shift+Tab
    end)
  end
  local at = js.window.document.activeElement
  if at and nav.contains(at) then toFind(at) end
  return true
end

-- Have SilverBullet ask for the rows of `list`. It hears that only once the tree is up,
-- and the first rows can take a while: then it is told again.
function tl.refreshPanel(list, tries)
  local asked = {}
  list.asked = asked
  event.dispatch(list.refresh)
  js.window.setTimeout(function()
    if list.asked == asked and tries > 1 and list.root.isConnected then tl.refreshPanel(list, tries - 1) end
  end, 1000)
end

-- Bring the panel up to date, when it is open and its rows no longer hold. `changedPage`
-- is the page that was indexed; when that is the one you are typing in, once you pause.
function tl.loadPanel(changedPage)
  local list = tl.panelList
  if not list or not list.root.isConnected then return end
  local at = js.window.document.activeElement
  local typing = changedPage and at and at.matches(".cm-content") and changedPage == editor.getCurrentPage()
  if list.timer then js.window.clearTimeout(list.timer) end
  list.timer = js.window.setTimeout(function()
    list.timer = nil
    if not list.root.isConnected then return end
    if list.data == tl.focusNow() then return end
    local had = js.window.document.activeElement
    had = had and list.root.contains(had) and had
    tl.refreshPanel(list, 5)
    -- the row with the focus may go
    if had then js.window.setTimeout(function() tl.holdFocus(list.root, had.closest(".tl-task"), true) end, 200) end
  end, typing and 300 or changedPage and 50 or 0)
end

view.define {
  name = "throughline.focus",
  title = "Focus",
  command = "Throughline: Toggle Focus",
  key = "Mod-. m",
  dock = "rhs",
  -- not "bhs": the bottom panel is outside #sb-main, where no list style reaches
  supportedDocks = { "rhs", "lhs", "page-top" },
  content = function()
    if not tl.panelList then focusFrame({}, false) end
    local list = tl.panelList
    local function mount(tries)
      if tl.mountPanel(list) then
        tl.loadPanel()
      elseif tries > 0 then
        js.window.setTimeout(function() mount(tries - 1) end, 50)
      end
    end
    js.window.setTimeout(function() mount(40) end, 0)
    -- an element of its own each time: the old one is taken away after this
    return widget.html(dom.div { list.root })
  end,
}
command.define { name = "Throughline: Toggle Focus", icon = "panel-right" }

--[==[ -------------------------------------------------------------------------
-- Projections
--
-- A projection is an ordinary link to a task page, `- [[Tasks/x|alias]]`.
-- SilverBullet draws it as a link; Throughline adds data-tl-state and
-- data-tl-due attributes to every such link in the editor, and the
-- stylesheet draws the state's icon in front of it and the due date after
-- it. Pressing the icon or the date opens a panel for editing the task.
--------------------------------------------------------------------------- ]==]

--[==[ The state of task page `page`, or nil if it is not one. Cached in
-- tl.stateMap, which is cleared when SilverBullet indexes a page in the task
-- folder (see below) and rebuilt the next time something asks. In case an
-- index event is missed, a map older than STATE_MAX_AGE seconds is also
-- dropped when it is next read: no timer, so an idle page costs nothing. ]==]
local STATE_MAX_AGE = 60
local function stateCacheFresh()
  if tl.stateMap and clock() - (tl.stateMapAt or 0) > STATE_MAX_AGE then tl.stateMap = nil end
  return tl.stateMap ~= nil
end

function tl.stateOf(page)
  if not stateCacheFresh() then
    local turn, m, due, tasks = tl.turn, {}, {}, {}
    for _, t in ipairs(tl.sources(nil)) do
      m[t.page] = t.state
      tasks[t.page] = t
    end
    -- task pages written moments ago, which the index does not know yet
    for p, w in pairs(tl.pending) do
      if m[p] == nil and clock() - w.at <= 20 then m[p] = w.state end
    end
    -- due dates set moments ago, likewise; the others come from the task when asked for
    for p, w in pairs(tl.pendingDue) do
      local t = tasks[p]
      if clock() - w.at > 20 or t and (t.due or t.written and t.written.due or false) == w.due then
        tl.pendingDue[p] = nil
      else
        due[p] = w.due
      end
    end
    -- a page indexed meanwhile may be missing: then the map is made again next time
    tl.stateMap, tl.dueMap, tl.sourceMap, tl.titleMap, tl.stateMapAt = m, due, tasks, {}, clock() - (turn == tl.turn and 0 or 1000)
  end
  return tl.stateMap[page]
end

-- Whether the task of page `page` is finished: by its state, or by a `done:`
-- attribute, which the board and the overview count too.
function tl.isFinished(page)
  local st = tl.stateOf(page)
  if st == nil or tl.isClosedState(st) then return st ~= nil end
  local t = tl.sourceMap and tl.sourceMap[page]
  return t ~= nil and tl.taskCategory(t) == "done" and not tl.isClosedState(t.state)
end

--[==[ The title of task page `page`, from the same cache. A page just written can be
-- out of the index for a moment: then from its text. The page name when that has
-- no task. ]==]
function tl.titleOf(page)
  if not stateCacheFresh() then tl.stateOf(page) end
  local title = tl.titleMap and tl.titleMap[page]
  local t = not title and tl.sourceMap and tl.sourceMap[page]
  if t then
    title = tl.titleText(t.name, page)
    if tl.titleMap then tl.titleMap[page] = title end
  end
  if title or not startsWith(page, tl.taskFolder()) then return title or basename(page) end
  local ok, text = pcall(tl.read, page)
  local s, e = taskLineIn(ok and text or "")
  if not s then return basename(page) end
  return tl.titleText(string.sub(text, s + taskMark(string.sub(text, s, e), ""), taskEndIn(text, s, e)), page)
end

-- The due date of task page `page`, what is written there when that is no date,
-- or false; from the same cache.
function tl.dueOf(page)
  if not stateCacheFresh() then tl.stateOf(page) end
  local due = tl.dueMap and tl.dueMap[page]
  if due ~= nil then return due end
  local t = tl.sourceMap and tl.sourceMap[page]
  return t and (t.due or t.written and t.written.due) or false
end

-- Record that Throughline just gave task page `page` the state `state`.
function tl.noteState(page, state)
  tl.pending[page] = state and { state = state, at = clock() } or nil
  if tl.stateMap then tl.stateMap[page] = state end
end

--[==[ Mark every link to a task page in the editor with its state. Links
-- outside the task folder are skipped before the cache is asked, so a page
-- without task links never rebuilds it.
--
-- One at a time: as a page opens this is asked for in every frame, while the first
-- still waits for the index. It then looks once more. ]==]
function tl.markLinks()
  if tl.marking and clock() - tl.marking.at < 10 then
    tl.marking.again = true
    return
  end
  local run = { at = clock() }
  tl.marking = run
  local ok, err = pcall(function()
    tl.markLinksNow()
    if run.again then tl.markLinksNow() end
  end)
  if tl.marking == run then tl.marking = nil end
  if not ok then error(err) end
end

function tl.markLinksNow()
  local links = js.window.document.querySelectorAll("#sb-main a.sb-wiki-link")
  local now = today()
  local folder = tl.taskFolder()
  for i = 0, links.length - 1 do
    local a = links.item(i)
    local page = a.getAttribute("href") or ""
    local st = startsWith(page, folder) and tl.stateOf(page)
    if st then
      local shown = shownState(st)
      if a.getAttribute("data-tl-state") ~= shown then a.setAttribute("data-tl-state", shown) end
      -- the due date, drawn after the link by the stylesheet; red once past
      local due = tl.dueOf(page)
      local label = due and shortDate(due) or nil
      if a.getAttribute("data-tl-due") ~= label then
        if label then a.setAttribute("data-tl-due", label) else a.removeAttribute("data-tl-due") end
      end
      local late = (due and due < now and tl.dateOf(due) and not tl.isFinished(page)) and "1" or nil
      if a.getAttribute("data-tl-late") ~= late then
        if late then a.setAttribute("data-tl-late", late) else a.removeAttribute("data-tl-late") end
      end
    end
  end
end

--[==[ Bring board cards and Focus rows on screen in line with the current task
-- states, right after Throughline changed one from a projection's panel.
-- Changes made anywhere else reach the widgets when SilverBullet re-runs
-- them after indexing. ]==]
function tl.syncWidgets()
  local doc = js.window.document
  local cards = doc.querySelectorAll(".tl-card[data-state]")
  for i = 0, cards.length - 1 do
    local c = cards.item(i)
    local st = tl.stateOf(c.getAttribute("data-page"))
    if st and st ~= c.getAttribute("data-state") then placeCard(c, st) end
  end
  local rows = doc.querySelectorAll(".tl-focus .tl-task")
  for i = 0, rows.length - 1 do
    local r = rows.item(i)
    local page = string.match(r.getAttribute("data-path"), "\tp:(.*)$")
    local st = page and tl.stateOf(page)
    if st and not r.classList.contains(stateClass(st)) then markRow(r, st) end
  end
end

-- Redraw everything that shows task states, after Throughline changed one.
function tl.refreshStates()
  pcall(tl.markLinks)
  pcall(tl.syncWidgets)
end

--[==[ The popover a projection's icon opens: the task's state as a row of icons,
-- its dates and progress (attrForm), and Delete. It is plain DOM appended to
-- <body>, outside the editor, placed under the link. Every change writes at
-- once; Escape, Done, scrolling or a click outside closes it. It has the focus
-- while it is open, so that keys are for it and not for the page.
-- The focus goes back at once with `back`; else a click or a window that opens
-- may take it, and it goes back when that did not happen. ]==]
function tl.closePopover(back)
  if tl.popover then
    tl.popover.remove()
    tl.popover = nil
    tl.popoverPage = nil
    if back then tl.focusBack() else tl.focusBackSoon(0) end
  end
end

-- after a window or a notification that is closing has gone
function tl.focusBackSoon(ms)
  js.window.setTimeout(function() tl.focusBack() end, ms or 100)
end

--[==[ With the focus nowhere, Backspace, Enter, Tab and the like change the page at
-- a text cursor that does not show. So once a panel has closed, and later when
-- what had the focus since is gone (tl.onEditorChange), it goes to where it was
-- before the panel (tl.popoverBack), to what was drawn in its place, or to the
-- editor, which shows its cursor. A press of the mouse on the page ends
-- that; one in a window or a notification does not, as those go away.
-- The editor's scroller, which a click beside the text can give the focus, is
-- nowhere too. ]==]
function tl.focusBack()
  local to, doc = tl.popoverBack, js.window.document
  -- not one that is hidden: a deleted card, a row the filter now leaves out
  local function shows(el) return el.isConnected and el.getClientRects().length > 0 end
  if not to or tl.popover or (shows(doc.activeElement) and not doc.activeElement.matches("body, .cm-scroller")) then return end
  if not to.isConnected and to.closest(".tl-taskbar") then to = doc.querySelector(".tl-taskbar button") end
  if not to or not shows(to) or to == doc.body then
    to = tl.popoverWidget
    if to and not to.isConnected then
      tl.clicked = to
      tl.refocus()
      if tl.clicked.isConnected then
        tl.popoverWidget = tl.clicked
        return
      end
      to = nil
    end
  end
  if not to then
    -- the editor's focus opens the keyboard of a touch screen, which has no such keys
    if js.window.matchMedia("(pointer: coarse)").matches then return end
    to = js.window.client.editorView.contentDOM
  end
  to.focus(js.tojs({ preventScroll = true }))
end

--[==[ The box of the panel's task on screen: its link, the Edit task button, or its
-- whole row in Focus. What was drawn again since is found: the row by its task,
-- as the list may have given the old element to another one, and of the links on
-- screen to the task page the one nearest to where the old one was. Nil when
-- there is none. ]==]
function tl.popoverTask()
  local a, w = tl.popoverAnchor, js.window
  local row = a.closest(".tl-task")
  if row then
    local own = string.gsub(attrSelector("data-path", "\tp:" .. tl.popoverPage), "=", "$=", 1)
    if not (row.isConnected and row.matches(own)) then
      local list = a.closest(".tl-focus")
      if not list or not list.isConnected then list = w.document end
      row = list.querySelector(".tl-focus .tl-task" .. own) or row
      a = row.querySelector(".sb-nav-icon") or row
    end
  elseif not a.isConnected and a.closest(".tl-taskbar") then
    a = w.document.querySelector(".tl-taskbar button") or a
  elseif not a.isConnected and tl.popoverBox then
    local links = w.document.querySelectorAll("#sb-main a.sb-wiki-link" .. attrSelector("href", tl.popoverPage))
    local was, nearest = tl.popoverBox, nil
    for i = 0, links.length - 1 do
      local b = links.item(i).getBoundingClientRect()
      local far = math.abs(b.left - was.left) + math.abs(b.top - was.top)
      if b.width > 0 and b.bottom > 0 and b.top < w.innerHeight and (not nearest or far < nearest) then
        a, nearest = links.item(i), far
      end
    end
  end
  local box = (row or a).getBoundingClientRect()
  if box.width == 0 then return nil end -- gone, or hidden by a filter
  tl.popoverAnchor, tl.popoverBox = a, box
  return box
end

--[==[ Place the panel: under its task, else above it, else beside it, else above or
-- under, where there is more room. It is held by the edge next to the task (or
-- the window) and is as high as the room there at most, with a scroll bar: so
-- the task stays in sight, also when a long blocker makes the panel higher. On
-- a phone the stylesheet makes it a sheet at the bottom, or with tl-pop-over at
-- the top. When the task is gone, the panel stays where it is, inside the window,
-- and may use all of its height. ]==]
function tl.placePopover()
  local pop, w = tl.popover, js.window
  local css, scrolled = pop.style, pop.scrollTop
  local r = tl.popoverTask()
  css.top, css.bottom = "", ""
  css.removeProperty("--tl-pop-room")
  local size = pop.getBoundingClientRect() -- depends on the states and the theme
  local right, bottom = w.innerWidth - 8, w.innerHeight - 8
  -- its top edge, or its bottom edge when that is the one held
  local left, top, low, room
  if r then
    pop.classList.remove("tl-pop-over")
    local under, over = math.max(8, r.bottom + 6), math.min(bottom, r.top - 6)
    local beside = r.right + 6
    if beside + size.width > right then beside = r.left - 6 - size.width end
    left, top, room = tl.popoverAnchor.getBoundingClientRect().left, under, bottom - under
    if size.height > room then
      if size.height > over - 8 and beside >= 8 then
        left, top = beside, math.max(8, r.top)
        room = bottom - top
        if size.height > room then low, room = bottom, bottom - 8 end
      elseif math.max(room, over - 8) < 120 then -- the task fills the window
        low, room = bottom, bottom - 8
      elseif over - 8 > room then
        low, room = over, over - 8
        pop.classList.add("tl-pop-over")
      end
    end
  else
    local at = tl.popoverAt or { left = 8, top = 8 }
    left, low = at.left, at.low
    local height = math.min(size.height, bottom - 8)
    if low then low = math.min(bottom, math.max(low, height + 8)) end
    top = math.max(8, math.min(at.top, bottom - height))
    room = low and low - 8 or bottom - top
  end
  left = math.max(8, math.min(left, right - size.width))
  tl.popoverAt = { left = left, top = top, low = low, room = room }
  css.left = left .. "px"
  if low then css.bottom = (w.innerHeight - low) .. "px" else css.top = top .. "px" end
  css.setProperty("--tl-pop-room", room .. "px")
  pop.scrollTop = scrolled
end

-- After a change the task may reach under the panel: a link that gets a due
-- date is longer, a Focus row that gets a chip can be higher.
function tl.clearOfPopover()
  if not tl.popover then return end
  local p, r = tl.popover.getBoundingClientRect(), tl.popoverTask()
  if r and p.left < r.right and r.left < p.right and p.top < r.bottom and r.top < p.bottom then tl.placePopover() end
end

--[==[ Open the panel for task page `page` next to element `anchor`. With
-- `keyboard`, the current state's button gets focus, so the panel can be
-- used without a mouse, and Escape gives focus back to `anchor`; else the
-- panel itself gets it, and Escape gives it back to what had it before. ]==]
function tl.openTaskPopover(page, anchor, keyboard)
  tl.closePopover()
  local states = stateButtons(tl.stateOf(page), function(state, button)
    local ok, edit = tl.changeState(page, state, button)
    if not (edit and edit.repeated) then return ok end
    if tl.popoverPage == page then tl.reopenPopover() end
  end)
  local subs = subtasksByPage(nil, { page })[page]
  local pop = dom.div {
    class = "tl-pop",
    role = "dialog",
    ["aria-label"] = "Edit task",
    tabindex = "-1",
    onkeydown = function(e) tl.panelKey(e, tl.popover) end,
    dom.div {
      class = "tl-pop-head",
      dom.a {
        class = "tl-pop-title",
        href = "/" .. page,
        onclick = function(e) e.preventDefault(); tl.closePopover(); editor.navigate(page) end,
        tl.titleElement(tl.titleOf(page), page),
      },
    },
    states,
    attrForm(page, tl.taskAttrs(page), subs, function()
      tl.refreshCard(page)
      tl.refreshStates()
      tl.clearOfPopover()
    end),
    dom.div {
      class = "tl-pop-foot",
      dom.button {
        class = "tl-button tl-ghost tl-delete",
        onclick = function() tl.closePopover(); tl.deleteTaskPage(page); tl.focusBackSoon() end,
        "Delete task page",
      },
      dom.span { class = "tl-spacer" },
      dom.button { class = "tl-button tl-pop-done", onclick = function() tl.closePopover(true) end, "Done" },
    },
  }
  pop.style.visibility = "hidden"
  js.window.document.body.appendChild(pop)
  tl.popover, tl.popoverPage, tl.popoverAnchor = pop, page, anchor
  tl.popoverAt, tl.popoverBox = nil, nil
  tl.placePopover()
  pop.style.visibility = ""
  local had = js.window.document.activeElement
  tl.popoverBack = (keyboard or anchor.closest(".tl-taskbar")) and anchor or had
  -- whether the editor would have the focus without the panel; see editor:pageLoaded
  tl.popoverEditing = had.matches("#sb-main .cm-content")
  tl.popoverWidget = tl.popoverBack.closest(WIDGETS) or anchor.closest(WIDGETS)
  local to = keyboard and (pop.querySelector(".tl-pop-state.tl-on") or pop.querySelector(".tl-pop-state")) or pop
  to.focus(js.tojs({ preventScroll = true }))
end

-- Open the panel anew where it is: its task has other dates now.
function tl.reopenPopover()
  local back, widget, editing = tl.popoverBack, tl.popoverWidget, tl.popoverEditing
  tl.openTaskPopover(tl.popoverPage, tl.popoverAnchor, true)
  tl.popoverBack, tl.popoverWidget, tl.popoverEditing = back, widget, editing
end

--[==[ The projection whose icon or due date is under the pointer of event `e`, or
-- nil. The stylesheet draws them before and after the link's text, so they are
-- what the link has left of its first line of text and right of its last. A
-- long link wraps; the date can be on a line of its own under the text. ]==]
local function projectionHit(e)
  local a = e.target.closest and e.target.closest("a.sb-wiki-link")
  if not a or not a.getAttribute("data-tl-state") then return nil end
  local range = js.window.document.createRange()
  range.selectNodeContents(a)
  local rs = range.getClientRects()
  if rs.length == 0 then return nil end
  local first, last = rs.item(0), rs.item(rs.length - 1)
  local onIcon = e.clientY <= first.bottom and e.clientX < first.left
  local onDue = a.getAttribute("data-tl-due")
    and (e.clientY > last.bottom or e.clientY >= last.top and e.clientX > last.right)
  if onIcon or onDue then return a end
  return nil
end

--[==[ Pressing the mouse on a projection's icon or date opens the popover. It
-- acts on mousedown, before the editor does: once the editor has focus, a
-- press on a line moves the cursor there and SilverBullet swaps the link for
-- its raw markdown, so a click handler would never see the link. The click
-- that follows is swallowed, so the link does not navigate; a press let go
-- outside the window has none, so the next press or key ends that. A press
-- outside an open popover closes it. ]==]
function tl.onLinkPress(e)
  tl.swallowClick = false
  if not tl.popover and e.target.closest and e.target.closest("#sb-main") then tl.popoverBack = nil end
  if tl.popover and not tl.picking and not (e.target.closest and e.target.closest(".tl-pop")) then tl.closePopover() end
  local a = e.button == 0 and projectionHit(e)
  if not a then return end
  e.preventDefault()
  e.stopPropagation()
  tl.swallowClick = true
  tl.openTaskPopover(a.getAttribute("href"), a)
end

function tl.onLinkClick(e)
  local a = js.window.document.activeElement
  tl.clicked = a and a.matches(WIDGETS) and a or nil
  if tl.swallowClick then
    tl.swallowClick = false
    e.preventDefault()
    e.stopPropagation()
    return
  end
  --[==[ a click on a task state in the editor text (not in a widget) only places
  -- the cursor (that happened on mousedown): SilverBullet would cycle the
  -- state, which gets in the way of editing it as text ]==]
  local st = e.target.closest and e.target.closest("#sb-main .cm-line [data-task-state]")
  if st and not st.closest('[contenteditable="false"]') then
    e.stopPropagation()
    return
  end
  -- a click without a press first, e.g. from the keyboard
  a = projectionHit(e)
  if not a then return end
  e.preventDefault()
  e.stopPropagation()
  tl.openTaskPopover(a.getAttribute("href"), a)
end

--[==[ After a command, such as Undo with Ctrl+. z, and after a picker, SilverBullet
-- gives the editor the focus, and keys would change the page behind an open panel.
-- The panel takes it back, at the control that had it. ]==]
function tl.onFocus(e)
  local pop = tl.popover
  if not pop or tl.picking then return end
  if pop.contains(e.target) then
    tl.popoverUsed = e.target
  elseif e.target.matches("#sb-main .cm-content") then
    tl.popoverEditing = true
    local to = tl.popoverUsed
    if not to or not pop.contains(to) then to = pop end
    to.focus(js.tojs({ preventScroll = true }))
  end
end

-- Every key press comes here first. Escape closes the panel.
function tl.onKeyDown(e)
  tl.swallowClick = false
  tl.passKey(e)
  tl.dropKey(e)
  if e.key == "Escape" and tl.popover and not tl.picking then tl.closePopover(true) end
end

--[==[ One set of document listeners, registered once: Space Lua re-runs this
-- file on every config reload, so a marker on <html> guards it. Clicks are
-- caught in the capture phase, before SilverBullet follows the link. Scrolling
-- closes the panel, as it stays where it is while its link moves; not the
-- scroll event, which also comes when a widget drawn again changes its height. ]==]
local root = js.window.document.documentElement
if root.getAttribute("data-tl-click") ~= "4" then
  root.setAttribute("data-tl-click", "4")
  local doc = js.window.document
  doc.addEventListener("mousedown", function(e) throughline.onLinkPress(e) end, true)
  doc.addEventListener("click", function(e) throughline.onLinkClick(e) end, true)
  doc.addEventListener("keydown", function(e)
    throughline.onKeyDown(e)
  end, true)
  for _, scroll in ipairs({ "wheel", "touchmove" }) do
    doc.addEventListener(scroll, function(e)
      if throughline.popover and not throughline.picking and not e.target.closest(".tl-pop") then throughline.closePopover(true) end
    end, js.tojs({ capture = true, passive = true }))
  end
end
if root.getAttribute("data-tl-focus") ~= "1" then
  root.setAttribute("data-tl-focus", "1")
  js.window.document.addEventListener("focusin", function(e) throughline.onFocus(e) end)
end
if root.getAttribute("data-tl-resize") ~= "1" then
  root.setAttribute("data-tl-resize", "1")
  -- once the editor has laid its lines out again
  js.window.addEventListener("resize", function()
    js.window.setTimeout(function() if throughline.popover then throughline.placePopover() end end, 100)
  end)
end

--[==[ The editor watcher: whenever the editor adds or replaces elements (a page
-- opens, lines scroll into view, a widget draws), mark the new projection
-- links in the next frame, instead of waiting for the tick. Our own attribute
-- changes add no elements, so they do not loop. ]==]
function tl.onEditorChange()
  pcall(heights.hold) -- not in the next frame: this one would show the jump
  pcall(tl.keepScroll)
  pcall(tl.refocus)
  pcall(tl.focusBack)
  if tl.markQueued then return end
  tl.markQueued = true
  js.window.requestAnimationFrame(function()
    tl.markQueued = false
    pcall(tl.markLinks)
    -- once the editor has scrolled to keep its place
    if tl.popover then js.window.setTimeout(function() pcall(tl.clearOfPopover) end, 100) end
  end)
end
local main = js.window.document.querySelector("#sb-main")
if main and root.getAttribute("data-tl-watch") ~= "1" then
  root.setAttribute("data-tl-watch", "1")
  local observer = js.new(js.window.MutationObserver, function() throughline.onEditorChange() end)
  observer.observe(main, js.tojs({ childList = true, subtree = true }))
end

--[==[ The bar at the top of a task page: an Edit task button that opens the same
-- panel as a projection's icon. The task line itself stays plain text. It is
-- a page-top view: SilverBullet runs `content` when a page opens, and again
-- when a query it ran changes. When the task is already known (the tl.stateOf
-- cache, a recent change of its state, or a positive answer remembered for
-- 20 seconds), no query runs, so edits to the page do not re-run it.
-- Otherwise the query below runs, and on a fresh client the bar appears once
-- the index has the task. ]==]
tl.taskPageSeen = tl.taskPageSeen or {}
local function isTaskPage(page)
  local p = tl.pending[page]
  if p and clock() - p.at <= 20 then return true end
  if tl.stateMap and tl.stateMap[page] then return true end
  local seen = tl.taskPageSeen[page]
  if seen and clock() - seen <= 20 then return true end
  local own
  if tl.known.task then
    own = tl.ownTask(tl.indexed("task").pages[page] or {})
  else -- as the page loads
    --[==[ A task read straight from the index's storage will do, and is there at once: the
    -- query looks at every task. It decides when there is none, or no such storage. ]==]
    tl.kinds.task.ask()
    local ok, there = pcall(function() return tl.byPage(tl.kinds.task, tl.stored(tl.kinds.task, page))[page] end)
    own = ok and there and tl.ownTask(there)
  end
  if not own and not tl.known.task then
    local current = page
    own = #query[[from t = index.tasks() where t.tag == "task" and t.page == current and not t.parent limit 1]] > 0
  end
  if own then
    tl.taskPageSeen[page] = clock()
    return true
  end
  return false
end

view.define {
  name = "throughline.taskbar",
  dock = "page-top",
  frame = "minimal",
  content = function()
    local page = editor.getCurrentPage()
    if not startsWith(page, tl.taskFolder()) or not isTaskPage(page) then return "" end
    return widget.html(dom.div {
      class = "tl-taskbar",
      dom.button {
        class = "tl-button",
        title = "Edit this task's state, dates, blocker and progress",
        -- a click from the keyboard has no detail
        onclick = function(e) tl.openTaskPopover(page, e.target.closest("button"), e.detail == 0) end,
        "Edit task",
      },
    })
  end,
}

--[==[ On project pages the board replaces SilverBullet's Linked Tasks and Linked
-- Mentions panels. The `project` tag gives those pages the class
-- tl-project-page (the boot block at the end of this page), and the
-- stylesheet hides the panels on them; no code runs for it. ]==]

--[==[ The state cache goes stale when SilverBullet indexes a task page: after a
-- write from Throughline, an edit, or a change synced from elsewhere. The
-- next markLinks, on the tick, rebuilds it once. A project page's lists may
-- have changed: its boards on screen count again what they leave out. ]==]
event.listen {
  name = "page:indexed",
  run = function(e)
    local page = tostring(e.data or "")
    tl.pageChanged(page) -- one that was deleted is there again
    tl.tellTabs(page)
    tl.loadPanel(page)
    tl.projectSet, tl.projectTurn = nil, tl.projectTurn + 1
    if startsWith(page, tl.taskFolder()) then
      tl.stateMap = nil
      -- Put back by someone before the index had Throughline's change, the
      -- index is as it was, and SilverBullet draws no widget again.
      local ok, other = pcall(tl.checkPending, page)
      if ok and other then
        pcall(tl.refreshCard, page)
        tl.refreshStates()
      end
    end
    pcall(tl.relist, page)
    pcall(tl.projectChanged, page)
  end,
}
-- A page that became a project, or is none any more, changes the chips in the Focus lists
-- on pages. SilverBullet draws those again for tasks only.
function tl.projectChanged(page)
  local drawn = tl.projectsDrawn
  if not drawn or not js.window.document.querySelector(".tl-focus:not(.tl-focus-panel)") then return end
  if (tl.projectPages()[page] ~= nil) ~= (drawn[page] ~= nil) then event.dispatch("throughline:page-gone") end
end
--[==[ The tabs of one browser share the index, and only the tab that indexed a page hears of
-- it: it tells the others, so that they do not go on with what they kept (tl.known). A
-- page that was deleted goes with a line break before its name, which no name has. ]==]
function tl.tellTabs(page, gone)
  if tl.channel then tl.channel.postMessage((gone and "\n" or "") .. page) end
end
function tl.heard(said)
  local gone = string.sub(said, 1, 1) == "\n"
  tl.pageChanged(gone and string.sub(said, 2) or said, gone)
  tl.stateMap, tl.projectSet, tl.projectTurn = nil, nil, tl.projectTurn + 1
end
pcall(function()
  if tl.channel then tl.channel.close() end
  tl.channel = js.new(js.window.BroadcastChannel, "throughline:" .. js.window.document.baseURI)
  tl.channel.onmessage = function(e) tl.heard(tostring(e.data or "")) end
end)
event.listen {
  name = "file:deleted",
  run = function(e)
    -- the index has its tasks for a moment more, and does not say when they are gone
    local page = string.match(tostring(e.data or ""), "^(.*)%.md$")
    if page then
      tl.pageChanged(page, true)
      tl.tellTabs(page, true)
    end
    tl.stateMap, tl.projectSet, tl.projectTurn = nil, nil, tl.projectTurn + 1
    tl.loadPanel()
    event.dispatch("throughline:page-gone") -- the Focus lists on pages
  end,
}

event.listen {
  name = "editor:pageLoaded",
  run = function()
    --[==[ SilverBullet gives the editor the focus before the page has loaded, and the
    -- panel took it (tl.onFocus): the new page's editor gets it back. On a touch
    -- screen only then: tl.focusBack does not give it the focus of itself. ]==]
    if tl.popover then
      local doc = js.window.document
      tl.popoverBack, tl.popoverWidget = tl.popoverEditing and doc.querySelector("#sb-main .cm-content") or doc.body, nil
      tl.closePopover(true)
    end
    tl.popoverBack = nil
    tl.boardScroll = {} -- a page starts at the first column each time it opens
    pcall(tl.markLinks)
  end,
}

--[==[ -------------------------------------------------------------------------
-- Background tick
--
-- Once a second, while the tab is visible: mark projection links (their
-- states change when a task page is indexed). It is cheap when nothing
-- changed. Board cards and Focus rows need no step: SilverBullet re-runs
-- those widgets when a task they show changes.
--------------------------------------------------------------------------- ]==]

event.listen {
  name = "cron:secondPassed",
  run = function()
    if js.window.document.visibilityState == "hidden" then return end
    tl.stateCache = nil
    pcall(tl.markLinks)
  end,
}

--[==[ -------------------------------------------------------------------------
-- Task commands
--
-- Make task page (and Promote subtask, the same command) moves a task into a
-- page of its own and leaves a projection where it was. Delete task page
-- removes the page and every projection of it.
--------------------------------------------------------------------------- ]==]

-- a free page name in the task folder for a task's text: "rerun-load-test",
-- "rerun-load-test-2", ...
function tl.slugFor(text)
  local s = string.lower(tl.plainText(text))
  s = string.gsub(s, "[^%w]+", "-")
  s = string.gsub(string.gsub(s, "^%-+", ""), "%-+$", "")
  if #s > 40 then s = string.gsub(string.sub(s, 1, 40), "%-[^%-]*$", "") end
  if s == "" then s = "task" end
  local candidate, n = s, 2
  while pageExists(tl.taskFolder() .. candidate) do
    candidate = s .. "-" .. n
    n = n + 1
  end
  return candidate
end

--[==[ Where the whole lines `want`, at offset `from` of `before`, are in `now`:
-- still at `from` if nothing above them changed, else at their only
-- occurrence. nil when they are gone or there are several. ]==]
local function lineSpan(before, now, from, want)
  local n = #want
  local function whole(p)
    return string.sub(now, p, p + n - 1) == want
      and (p == 1 or string.sub(now, p - 1, p - 1) == "\n")
      and (p + n > #now or string.sub(now, p + n, p + n) == "\n")
  end
  if string.sub(now, 1, from) == string.sub(before, 1, from) and whole(from + 1) then
    return from, from + n
  end
  local found
  local p = 1
  while p <= #now + 1 do
    if whole(p) then
      if found then return nil end
      found = p
    end
    local e = string.find(now, "\n", p, true)
    if not e then break end
    p = e + 1
  end
  if not found then return nil end
  return found - 1, found - 1 + n
end

--[==[ A prompt lets the page change under it: another client's edit merges into
-- the editor while it is open. So offsets read before a prompt are found
-- again in the current text before anything is written at them. Returns
-- the fresh from, to and the current text, or nil after saying why. ]==]
local function relocate(before, from, to)
  local now = editor.getText()
  local f, t = lineSpan(before, now, from, string.sub(before, from + 1, to))
  if not f then
    editor.flashNotification("The page changed while you were typing and the task line could not be found again. Nothing was changed.", "error")
    return nil
  end
  return f, t, now
end

-- The task under the cursor and everything nested below it. `pg` is
-- tl.readPage(text), when the caller has it.
local function blockAt(text, cursor, pg)
  local at = tl.lineAt(text, cursor + 1)
  local line = splitLines(text)[at] or ""
  local p = taskMark(line, "[ \t]*")
  if not p or string.sub(line, p + 1, p + 1) ~= " " then return nil end
  pg = pg or tl.readPage(text)
  local texts, kinds, depths = pg.ls, pg.kinds, pg.depths
  local indent = indentOf(line)
  local last = tl.taskItemEnd(texts, at, kinds)
  local mark = itemMark(line)
  -- on its own page the task is a plain "- [state] text"
  local block = { "- " .. string.sub(texts[at], #mark + 1) }
  for i = at + 1, last do table.insert(block, tl.outdentLine(texts[i], indent)) end
  -- the nearest project link above, for a task that inherits its project
  local inherited
  local need = indent
  for i = at - 1, 1, -1 do
    if need == 0 then break end
    local l = texts[i]
    -- a line that goes on the text of a list item, maybe another task, is no parent
    if not (kinds[i] == "on" and depths[i] > 0) and not string.match(l, "^%s*$") and indentOf(l) < need then
      inherited = inherited or projectIn(tl.ownWords(pg, i))
      need = indentOf(l)
    end
  end
  return {
    from = pg.starts[at] - 1,
    to = pg.starts[last + 1] - 2,
    mark = mark,
    lines = block,
    nested = indent > 0,
    inheritedProject = inherited,
  }
end

--[==[ Move the task under the cursor, with its subtasks, to a new task page and
-- leave a projection in its place. On a nested task of a task page this is
-- promotion: the new page records `partOf` its parent. With `suggested`
-- the page takes the suggested name without asking. ]==]
function tl.makeTaskPage(suggested, oneLine)
  local nobody = unattended("throughline.newTask(text, project, state)")
  if nobody then return nil, nobody end
  local page = editor.getCurrentPage()
  local before = editor.getText()
  local pg = tl.readPage(before)
  local b = blockAt(before, editor.getCursor(), pg)
  if not b then
    editor.flashNotification("Put the cursor on a task first", "error")
    return
  end
  local folder = tl.taskFolder()
  if startsWith(page, folder) then
    local own = taskLineIn(before)
    if own and own - 1 >= b.from and own - 1 <= b.from + #b.mark then
      editor.flashNotification("This page is that task's page already", "error")
      return
    end
  end
  -- with `oneLine` what is below the task's line is not its text: /task on a heading
  local n = oneLine and 1 or tl.textEnd(b.lines, 1)
  local alias = tl.plainText(string.gsub(tl.joinText(b.lines, n), "^[-*] %[[^%]]*%]%s*", ""))
  if trim(alias) == "" then
    editor.flashNotification("Give the task some text first", "error")
    return
  end
  -- the field starts empty: Enter takes the suggestion, typing replaces it
  local slug = tl.slugFor(alias)
  if not suggested then
    local typed = editor.prompt("Task page name (Enter for " .. folder .. slug .. ")", "")
    if typed == nil then return end
    if trim(typed) ~= "" then slug = trim(typed) end
  end
  local target = folder .. slug
  if pageExists(target) then
    editor.flashNotification(target .. " already exists", "error")
    return
  end
  --[==[ the source names its project explicitly: its own, else that of the nearest
  -- line above it that has one, else that of the task page or project page it
  -- came from ]==]
  local own = tl.ownWords(pg, tl.lineAt(before, b.from + 1))
  local project = projectIn(own) or b.inheritedProject
    or startsWith(page, folder) and tl.projectOfPage(pg, b.from)
    or isProject(page) and page
  if project and not tl.linksTo(own, project) then b.lines[n] = b.lines[n] .. " [[" .. project .. "]]" end
  local body = table.concat(b.lines, "\n") .. "\n"
  local promoted = b.nested and startsWith(page, folder)
  if promoted then body = body .. "\n[partOf: [[" .. page .. "]]]\n" end
  -- find the block again after the prompt: unchanged, and no new subtask
  local from, to, now = relocate(before, b.from, b.to)
  if not from then return end
  if now ~= before then pg = tl.readPage(now) end
  local again = blockAt(now, from, pg)
  if not again or again.to ~= to then
    editor.flashNotification("The task changed while you were typing. Nothing was changed.", "error")
    return
  end
  local ok, err = pcall(createTaskPage, target, body)
  if not ok then
    editor.flashNotification("Could not create " .. target .. ": " .. tostring(err), "error")
    return
  end
  -- and once more, for an edit that arrived while the page was written
  local after
  from, to, after = relocate(now, from, to)
  if not from then
    editor.flashNotification("Created " .. target .. ", but the task line moved meanwhile: replace it with a link to the page by hand", "error")
    return
  end
  local link = tl.linkTo(target, alias)
  if after ~= now then pg = tl.readPage(after) end
  local at, last = tl.lineAt(after, from + 1), tl.lineAt(after, to + 1)
  editor.replaceRange(from, to, b.mark .. link .. (tl.needsBlank(pg, at, last, b.mark .. link) and "\n" or ""))
  if project and project ~= page and pageExists(project) then
    editLines(project, function(ls) appendToList(ls, "- " .. link) end)
  end
  tl.noteState(target, string.match(b.lines[1], "^[-*] %[([^%]]*)%]"))
  editor.flashNotification(named(alias) .. (promoted and " promoted to a task page" or " created"))
end

-- the first link into the task folder on line `text`, or nil
local function taskLinkOnLine(text)
  return string.match(text or "", "%[%[(" .. escapePattern(tl.taskFolder()) .. "[^%]|]+)")
end

-- the task page a delete acts on: the open page if it is one, otherwise the
-- task page linked from the line under the cursor
local function taskPageAtCursor()
  local page = editor.getCurrentPage()
  if startsWith(page, tl.taskFolder()) then return page end
  local line = editor.getCurrentLine()
  return taskLinkOnLine(line and line.text)
end

--[==[ Throughline: Open task. Open the task linked from the cursor line (a
-- projection, a blockedBy, ...) with the cursor inside its state brackets,
-- so the keyboard edits the task as text. Alt+Left comes back. ]==]
function tl.openTaskAtCursor()
  local line = editor.getCurrentLine()
  local target = taskLinkOnLine(line and line.text)
  if not target then
    editor.flashNotification("No task link on this line", "error")
    return
  end
  if not pageExists(target) then
    editor.flashNotification("No task page " .. target, "error")
    return
  end
  local s = taskLineIn(tl.read(target) or "")
  -- s is the "-" of "- [": two characters on is just inside the bracket
  editor.navigate(s and (target .. "@" .. (s + 2)) or target)
end

--[==[ The subtasks of the task on task page text `text`: each task line nested
-- directly under it, with everything nested below that line, unindented. And
-- what else is on the page, which goes with it: { notes = true when there is
-- any text, tasks = how many tasks }. And the words of each subtask (tl.ownWords). ]==]
local function subtaskBlocks(text)
  text = string.gsub(text, "\r\n", "\n")
  local other = { notes = false, tasks = 0 }
  local s = taskLineIn(text)
  if not s then return {}, other, {} end
  local pg, at, own = tl.readPage(text), tl.lineAt(text, s), {}
  local ls, kinds, depths = pg.ls, pg.kinds, pg.depths
  local first, stop = at, tl.taskItemEnd(ls, at, kinds)
  while kinds[first + 1] == "on" do first = first + 1 end
  local blocks, cur, childIndent, childEnd = {}, nil, 0, 0
  local function left(l)
    if not string.find(l, "%S") then return end
    if taskMark(l, "[%s>]*") then other.tasks = other.tasks + 1 else other.notes = true end
  end
  for i = first + 1, stop do
    local l = ls[i]
    local ind = indentOf(l)
    if string.find(l, "%S") then
      if kinds[i] == "block" and i > childEnd and startsBlock(l, true) then
        childIndent = ind
        cur = nil
        -- not a task under another item
        if taskMark(l, "[ \t]*") and depths[i] <= 1 then
          cur, childEnd = { lines = {} }, tl.taskItemEnd(ls, i, kinds)
          table.insert(blocks, cur)
          table.insert(own, tl.ownWords(pg, i))
          l = string.rep(" ", ind) .. "- " .. string.sub(l, #itemMark(l) + 1)
        end
      end
    end
    if cur then table.insert(cur.lines, tl.outdentLine(l, childIndent)) else left(l) end
  end
  for i = stop + 1, #ls do left(ls[i]) end
  for _, b in ipairs(blocks) do
    while string.match(b.lines[#b.lines], "^%s*$") do table.remove(b.lines) end
    b.title = tl.plainText(string.gsub(tl.joinText(b.lines, tl.textEnd(b.lines, 1)), "^- %[[^%]]*%] ?", ""))
  end
  return blocks, other, own
end

--[==[ Make each subtask block a task page of its own, linked to `project` unless
-- it names one itself in `words`, the words of each, and listed on its project's
-- page, as Make task page would. Each write that succeeds is noted in `done`, so a caller can say
-- what happened if one throws. ]==]
local function promoteSubtasks(blocks, words, project, done)
  local folder = tl.taskFolder()
  local order, listed = {}, {}
  for i, b in ipairs(blocks) do
    local lines = { table.unpack(b.lines) }
    local own = projectIn(words[i]) or project
    if own and not tl.linksTo(words[i], own) then
      local n = tl.textEnd(lines, 1)
      lines[n] = lines[n] .. " [[" .. own .. "]]"
    end
    local slug = tl.slugFor(b.title)
    local target = folder .. slug
    createTaskPage(target, table.concat(lines, "\n") .. "\n")
    tl.noteState(target, stateIn(lines[1]))
    table.insert(done, "created " .. target)
    if own then
      if not listed[own] then listed[own] = {}; table.insert(order, own) end
      table.insert(listed[own], "- " .. tl.linkTo(target, b.title ~= "" and b.title or slug))
    end
  end
  for _, name in ipairs(order) do
    if pageExists(name) then
      editLines(name, function(ls)
        for _, pr in ipairs(listed[name]) do appendToList(ls, pr) end
      end)
      table.insert(done, "listed them on " .. name)
    end
  end
end

--[==[ What to do with a task page's subtasks when it is deleted, asked in one
-- picker that also says which projections go: "keep" makes them task pages
-- of their own, "delete" deletes them too, nil cancels. The choice is then
-- confirmed once more, with the subtasks listed. ]==]
local function askAboutSubtasks(target, blocks, words, project, projections, other)
  local n = #blocks
  local name = tl.titleOf(target)
  local title = "Delete \"" .. name .. "\"? It has " .. n .. " subtask(s)"
  local choice = pick(title, {
    { name = "Delete it, and make its " .. n .. " subtask(s) tasks of their own", value = "keep" },
    { name = "Delete it and its " .. n .. " subtask(s)", value = "delete" },
  })
  if not choice then return nil end
  local list = {}
  local rest = false -- whether any goes to `project`, not to one it names itself
  for i, b in ipairs(blocks) do
    local own = choice.value == "keep" and projectIn(words[i]) or project
    rest = rest or own == project
    table.insert(list, "• " .. b.title .. (own ~= project and ", in " .. basename(own) or ""))
  end
  local msg
  if choice.value == "keep" then
    msg = "Delete \"" .. name .. "\" and make these " .. n .. " subtask(s) tasks of their own" ..
      (project and rest and (", in " .. basename(project)) or "") .. "?\n\n" .. table.concat(list, "\n")
  else
    msg = "Delete \"" .. name .. "\" and these " .. n .. " subtask(s) for good?\n\n" .. table.concat(list, "\n")
  end
  if projections ~= "" then msg = msg .. "\n\nThis also removes " .. projections end
  -- this delete is immediate: there is no Undo afterwards
  if choice.value == "keep" then
    local goes = {}
    if other.notes then table.insert(goes, "its notes") end
    if other.tasks > 0 then table.insert(goes, other.tasks .. " other task(s) on the page") end
    if #goes > 0 then msg = msg .. "\n\nDeleted with it: " .. table.concat(goes, " and ") .. "." end
    msg = msg .. "\n\nThis cannot be undone."
  end
  if not editor.confirm(msg, { destructive = true }) then return nil end
  return choice.value
end

--[==[ Deletes not finished yet, in clientStore: target -> { at (os.time()),
-- title, text (the task page's own text), pages = { { page, before, after } } },
-- enough to check the page is unchanged and for
-- tl.undoDelete. Read and written only when a delete starts or ends. ]==]
local PENDING_DELETES_KEY = "throughline.pendingDeletes"
local function pendingDeletes()
  local out = {}
  local all = storeGet(PENDING_DELETES_KEY)
  if type(all) == "table" then
    for k, v in pairs(all) do out[k] = v end
  end
  return out
end

-- remember the delete of `target` (`text`: the page's text; `pages`: its
-- removed projections), or forget it (`pages` nil)
local function rememberDelete(target, title, pages, text)
  local all = pendingDeletes()
  if pages then
    local saved = {}
    for _, p in ipairs(pages) do table.insert(saved, { page = p.page, before = p.before, after = p.after }) end
    all[target] = { at = os.time(), title = title, text = text, pages = saved }
  else
    all[target] = nil
  end
  storeSet(PENDING_DELETES_KEY, all)
end

--[==[ `text` without the projections of task page `target`, how many there were,
-- and how many of those lines stay without the link: a line with more on it
-- (a time entry, a note) or something nested under it keeps that, with the
-- task's title as plain text. ]==]
local function dropProjections(text, target, title)
  if not string.find(text, "[[" .. target, 1, true) then return text, 0, 0 end
  local ls = {}
  for line in string.gmatch(text .. "\n", "([^\n]*)\n") do table.insert(ls, line) end
  local out, n, kept = {}, 0, 0
  for i, l in ipairs(ls) do
    local page, mark = linkItem(l, true)
    if page == target then
      n = n + 1
      l = string.sub(l, #mark + 1)
      -- the title can have single brackets in it
      local link = string.match(l, "^%[%[[^%]]*%]%]") or string.match(l, "^%[%[[^%]|]+|.-%]%]")
      local rest = link and string.sub(l, #link + 1)
      if link and (string.find(rest, "%S") or itemEnd(ls, i) > i) then
        kept = kept + 1
        local alias = string.match(link, "|(.-)%]%]$")
        table.insert(out, mark .. (alias and alias ~= "" and alias or title) .. rest)
      elseif not link then
        table.insert(out, mark .. l)
      end
    else
      table.insert(out, l)
    end
  end
  return table.concat(out, "\n"), n, kept
end

-- The pages that hold projections of task page `target`: { { page, n } },
-- their total, and how many of the lines have more on them.
local function projectionsOf(target)
  local pages, count, kept, seen = {}, 0, 0, {}
  for _, r in ipairs(query[[from r = index.relations("mention") where r.to == target]]) do
    if not seen[r.page] then
      seen[r.page] = true
      local _, n, k = dropProjections(tl.read(r.page) or "", target, "")
      if n > 0 then
        table.insert(pages, { page = r.page, n = n })
        count, kept = count + n, kept + k
      end
    end
  end
  return pages, count, kept
end

--[==[ Bring the widgets on screen in line with tl.deleting. A delete, or its Undo,
-- can leave the index as it was, and then nothing draws them again. A style
-- hides the cards and rows at once; the event, SilverBullet's own for "the
-- index of tasks changed", has the widgets drawn again without them, which
-- puts the counts right; not when a page went for good (`gone`), as the index
-- can still have it. ]==]
function tl.showDeleting(gone)
  local doc, id = js.window.document, "tl-deleting"
  local style = doc.getElementById(id)
  if not style then
    style = doc.createElement("style")
    style.id = id
    doc.head.appendChild(style)
  end
  local css = {}
  for page in pairs(tl.deleting) do
    table.insert(css, ".tl-card" .. attrSelector("data-page", page) .. ", .tl-focus .tl-task:is("
      .. string.gsub(attrSelector("data-path", "\tp:" .. page), "=", "$=", 1) .. ", "
      .. string.gsub(attrSelector("data-path", "\t" .. page .. "@"), "=", "*=", 1) .. ") { display: none !important; }")
  end
  style.textContent = table.concat(css, "\n")
  tl.focusBack() -- the Delete button pressed is hidden with its card
  local boards = doc.querySelectorAll(".tl-board")
  for i = 0, boards.length - 1 do tl.recountUnlisted(boards.item(i)) end
  if not gone then event.dispatch("index:tag:task") end
end

--[==[ The page itself goes once the Undo is no longer offered (UNDO_WINDOW).
-- Writing a page back right after deleting it races SilverBullet's sync,
-- which can carry the deletion to the server after the page was written
-- again. Until then the widgets leave it out (tl.deleting), and clientStore
-- remembers it, in case the tab closes first. ]==]
local function delayDelete(target, title, pages, here, msg, text)
  tl.deleting[target] = true
  tl.showDeleting()
  local run = { title = title, text = text, pages = pages }
  tl.deleteRuns[target] = run
  rememberDelete(target, title, pages, text)
  changed(msg, function() return tl.undoDelete(target, pages, here) end, named(title) .. " restored")
  js.window.setTimeout(function() tl.finishDelete(target, run) end, UNDO_WINDOW * 1000)
end

--[==[ Delete a task page and every projection of it, after confirmation. A
-- projection here is a list item that starts with a link to the page; other
-- links to it stay, as links to a missing page. When the task has subtasks,
-- the user chooses whether they become tasks of their own or go too.
-- With `subtasks`, that choice ("keep" or "delete"), it asks and says nothing
-- and deletes the page at once, without an Undo: it returns the page's name,
-- or nil and why the page is still there. ]==]
function tl.deleteTaskPage(target, subtasks)
  local asks = subtasks == nil
  if asks then
    local nobody = unattended("throughline.deleteTaskPage(page, \"keep\" or \"delete\"), which is for the subtasks")
    if nobody then return nil, nobody end
    target = target or taskPageAtCursor()
  elseif subtasks ~= "keep" and subtasks ~= "delete" then
    return nil, "Say what happens to the subtasks: \"keep\" or \"delete\""
  elseif type(target) ~= "string" or not startsWith(target, tl.taskFolder()) then
    return nil, tostring(target) .. " is not a task page"
  end
  if not target or not pageExists(target) then
    if not asks then return nil, "No page " .. target end
    editor.flashNotification("No task page to delete here", "error")
    return
  end
  local pages, count, kept = projectionsOf(target)
  local where = {}
  for _, p in ipairs(pages) do table.insert(where, p.page .. " (" .. p.n .. ")") end
  local projections = count > 0 and (count .. " projection(s) on: " .. table.concat(where, ", ")) or ""
  if kept > 0 then
    projections = projections .. "\n\n" .. kept .. " of these lines have more on or under them. That stays, without the link."
  end
  -- with subtasks: one picker for what happens to them, then a confirmation;
  -- without: a single confirmation
  local pageText = tl.read(target) or ""
  local blocks, other, words = subtaskBlocks(pageText)
  local keep = false
  local project
  if #blocks > 0 then
    -- its own only: notes on the page do not put its subtasks in a project
    project = tl.projectOfTask(tl.readPage(pageText))
    local what = subtasks or askAboutSubtasks(target, blocks, words, project, projections, other)
    if not what then return end
    keep = what == "keep"
  elseif asks then
    local msg = "Delete \"" .. tl.titleOf(target) .. "\"?"
    if projections ~= "" then msg = msg .. "\n\nThis also removes " .. projections end
    if not editor.confirm(msg, { destructive = true }) then return end
  end
  -- the work that loses nothing comes first and the page goes last, so a
  -- failed write stops the delete while the page and its subtasks still exist
  local done = {}
  local title = tl.titleOf(target)
  local function stopped(err)
    local msg = "Did not delete " .. target .. ": " .. tostring(err) .. ". The page is still there" ..
      (#blocks > 0 and ", with its subtasks." or ".")
    if #done > 0 then msg = msg .. " Already done: " .. table.concat(done, ", ") .. "." end
    if keep and #done > 0 then
      msg = msg .. " The new task pages stay; remove them before deleting again, or it makes -2 copies."
    end
    if asks then editor.flashNotification(msg, "error") end
    return nil, msg
  end
  if keep then
    local ok, err = pcall(promoteSubtasks, blocks, words, project, done)
    if not ok then return stopped(err) end
  end
  for _, p in ipairs(pages) do
    local ok, err = pcall(withPage, p.page, function()
      p.before = tl.read(p.page)
      p.after = dropProjections(p.before, target, title)
      tl.write(p.page, p.after)
    end)
    if not ok then return stopped(err) end
    table.insert(done, "removed its projection(s) on " .. p.page)
  end
  local here = asks and editor.getCurrentPage() == target
  if here then editor.navigate("index") end
  tl.noteState(target, nil)
  if keep or not asks then
    -- the deletion reaches the server with the next sync, not instantly
    local ok, err = pcall(space.deletePage, target)
    if not ok then
      if here then editor.navigate(target) end
      return stopped(err)
    end
    if asks then editor.flashNotification(named(title) .. " deleted, " .. #blocks .. " subtask(s) kept as tasks") end
    return target
  end
  delayDelete(target, title, pages, here, named(title) .. " deleted", pageText)
end

--[==[ Whether task page `target` differs from what its delete saw: its text was
-- edited, or a page lists it again. The pages the delete took projections
-- from are read directly as well as asked of the index. ]==]
local function changedSince(target, text, pages)
  local ok, now = pcall(tl.read, target)
  if not ok or text == nil or now ~= text then return true end
  local _, count = projectionsOf(target)
  if count > 0 then return true end
  for _, p in ipairs(pages or {}) do
    local read, there = pcall(tl.read, p.page)
    local _, n = dropProjections(read and there or "", target, "")
    if n > 0 then return true end
  end
  return false
end

--[==[ Delete task page `target` for good, unless its delete was undone. `run` is
-- the delete this belongs to: after an Undo and another delete, the first
-- one's timer does nothing. A page edited or listed again meanwhile stays. ]==]
function tl.finishDelete(target, run)
  if not tl.deleting[target] or (run and tl.deleteRuns[target] ~= run) then return end
  run = run or tl.deleteRuns[target]
  local keep = run and pageExists(target) and changedSince(target, run.text, run.pages)
  -- undone while the pages were read
  if not tl.deleting[target] or tl.deleteRuns[target] ~= run then return end
  tl.deleting[target] = nil
  tl.deleteRuns[target] = nil
  rememberDelete(target, nil)
  if keep then
    tl.stateMap = nil
    tl.showDeleting()
    editor.flashNotification(named(run.title) .. " kept: it changed since its delete")
    return
  end
  local ok, err = pcall(space.deletePage, target)
  if ok then
    tl.pageChanged(target, true)
    tl.tellTabs(target, true)
    -- the lists on screen are a moment behind, and would show it once more
    js.window.setTimeout(function() tl.showDeleting(true) end, 2000)
  else
    tl.showDeleting()
    editor.flashNotification("Could not delete " .. target .. ": " .. tostring(err) ..
      ". The page is still there; its projections are gone.", "error")
  end
end

--[==[ Undo a delete: keep the task page, and put each projection back by
-- restoring the page it was on, as long as that page has not changed since
-- the delete. A page changed since is left alone and named. ]==]
function tl.undoDelete(target, pages, navigateBack)
  if not tl.deleting[target] then
    editor.flashNotification("Too late to undo: " .. target .. " is deleted", "error")
    return
  end
  tl.deleting[target] = nil
  tl.deleteRuns[target] = nil
  rememberDelete(target, nil)
  tl.stateMap = nil
  tl.showDeleting()
  local left = {}
  for _, p in ipairs(pages) do
    local ok, back = pcall(restorePage, p.page, p.before, p.after)
    if not (ok and back) then table.insert(left, p.page) end
  end
  if navigateBack then editor.navigate(target) end
  if #left > 0 then
    editor.flashNotification("Kept " .. target .. ", but not its projection(s) on " ..
      table.concat(left, ", ") .. ", which changed since. Add the link there by hand.", "error")
    return
  end
  return true
end

--[==[ A delete whose page was never deleted (the tab closed within its Undo
-- window) is remembered in clientStore and resumed on the next load: the
-- page is kept out of the widgets again, Undo is offered again for
-- UNDO_WINDOW seconds, and then the page goes. A delete less than
-- RESUME_AFTER seconds old may still belong to another open tab, so it is
-- looked at again once it is that old; resuming it first marks it as new,
-- so a second tab leaves it alone. Since that load can be days later, the
-- delete is only resumed while the page's text is exactly what it was and
-- no projection of it exists again; otherwise it is forgotten and the page
-- stays. This browser's copy of the space can be a sync behind, so it syncs
-- first (once per resumed delete, which is rare). ]==]
local RESUME_AFTER = UNDO_WINDOW + 5
function tl.resumeDelete(target)
  local e = pendingDeletes()[target]
  if not e or tl.deleting[target] then return end
  local wait = (tonumber(e.at) or 0) + RESUME_AFTER - os.time()
  if wait > 0 then
    js.window.setTimeout(function() tl.resumeDelete(target) end, wait * 1000)
    return
  end
  if not pageExists(target) then return rememberDelete(target, nil) end
  local title = e.title or basename(target)
  pcall(sync.performSpaceSync)
  if changedSince(target, e.text, e.pages) then
    rememberDelete(target, nil)
    editor.flashNotification(named(title) .. " kept: it changed since its delete")
    return
  end
  local pages = {}
  for _, p in ipairs(e.pages or {}) do
    table.insert(pages, { page = p.page, before = p.before, after = p.after })
  end
  tl.noteState(target, nil)
  delayDelete(target, title, pages, false, "Finishing the delete of " .. named(title), e.text)
end

function tl.resumeDeletes()
  for target in pairs(pendingDeletes()) do tl.resumeDelete(target) end
end

-- once per tab, a few seconds after it loaded
if not tl.deletesResumed then
  tl.deletesResumed = true
  js.window.setTimeout(function() pcall(tl.resumeDeletes) end, 10000)
end

command.define { name = "Throughline: Make task page", icon = "file-plus", requireMode = "rw", opensInput = true, run = function() throughline.makeTaskPage() end }
command.define { name = "Throughline: Promote subtask", icon = "arrow-up-from-line", requireMode = "rw", opensInput = true, run = function() throughline.makeTaskPage() end }
command.define { name = "Throughline: Delete task page", icon = "trash-2", requireMode = "rw", run = function() throughline.deleteTaskPage() end }
-- Ctrl+Z stays the editor's own undo
command.define { name = "Throughline: Undo", key = "Mod-. z", icon = "undo-2", requireMode = "rw", run = function() throughline.undoLast() end }

command.define { name = "Throughline: Open task", key = "Mod-. o", icon = "square-arrow-out-up-right", run = function() throughline.openTaskAtCursor() end }

--[==[ /task, on any line: an empty line, "- ", "- [ ] text", "- [DOING] text",
-- a heading or plain text. SilverBullet's own /task is merged under this one
-- and is not offered on a task line, so exceptContexts says where this one
-- is not. The line becomes a task (asking for its text when it has none)
-- and then gets its task page. After asking for the text it does not ask for
-- the page name too: an Enter pressed between two prompts would land in the
-- page and leave an empty task line (#43). ]==]
slashCommand.define {
  name = "task",
  displayName = "task", -- not the one of SilverBullet's own
  icon = "square-check",
  aliases = { "todo", "checkbox" },
  group = "Throughline",
  priority = 70,
  description = "Make a task page from this line",
  exceptContexts = { "FencedCode", "FrontMatter", "LuaDirective" },
  run = function()
    local line = editor.getCurrentLine()
    local text = line and line.text or ""
    if string.match(text, "^%s*>") then
      editor.flashNotification("A task page cannot be made from a quote", "error")
      return
    end
    if projectionOn(text) then
      editor.flashNotification("Already a task page", "error")
      return
    end
    text = string.gsub(text, "%s+$", "")
    -- a marker with nothing after it is one too
    local mark = itemMark(text .. " ")
    local body = string.sub(text, #(mark or string.match(text, "^%s*")) + 1)
    if not mark then
      mark = string.match(text, "^%s*") .. "- "
      body = string.gsub(body, "^#+%s+", "")
    end
    local state = " "
    if taskMark(text, "[ \t]*") then
      state, body = string.match(body, "^%[([^%]]*)%]%s*(.*)$")
    end
    body = trim(body)
    local from, to = line.from, line.to
    local asked = body == ""
    if asked then
      local before = editor.getText()
      body = editor.prompt("New task", "")
      if not body or trim(body) == "" then return end
      body = trim(body)
      -- the line may have moved while the prompt was open
      from, to = relocate(before, from, to)
      if not from then return end
    end
    local task = mark .. "[" .. state .. "] " .. body
    -- the lines under a heading, or under an empty line, are not the task's text
    local oneLine = asked or not itemMark(text .. " ") and string.find(text, "^%s*#+%s") ~= nil
    editor.replaceRange(from, to, task)
    editor.moveCursor(from + #task)
    throughline.makeTaskPage(asked, oneLine)
  end,
}

-- /throughline-overview: the projects overview and the Focus list, the two
-- lines of a main page, where the slash command ran.
slashCommand.define {
  name = "throughline-overview",
  icon = "layout-dashboard",
  aliases = { "overview" },
  group = "Throughline",
  priority = 10,
  description = "Add the projects overview and the Focus list here",
  run = function()
    slashCommand.insertBlock("${throughline.projects()}\n\n${throughline.focus()}")
  end,
}

--[==[ The snippets: /due, /scheduled, /repeat, /progress and /blocked write the same
-- [key: value] text you could type, for the names and formats that are hard
-- to remember. They act on the task line under the cursor. ]==]

-- the cursor line if it is a task line, else nil after saying why
local function taskLineAtCursor()
  local line = editor.getCurrentLine()
  local text = line and line.text or ""
  if projectionOn(text) then
    editor.flashNotification("This is a link to a task: open it first (Ctrl+. o)", "error")
    return nil
  end
  if not taskMark(text, "[%s>]*") then
    editor.flashNotification("Put the cursor on a task line", "error")
    return nil
  end
  return line
end

--[==[ Write [key: value] at the end of the task's text, or over the one there.
-- With `keep`, a value already there stays, and the value ends up selected
-- so typing replaces it; otherwise the cursor goes after the attribute. ]==]
local function attrSnippet(key, value, keep)
  local line = taskLineAtCursor()
  if not line then return end
  local page = editor.getText()
  -- the whole task: an attribute may stand on one of its further lines
  local last = tl.textEndAt(page, line.from + 1)
  local text = string.sub(page, line.from + 1,
    math.max(last, taskEndIn(page, line.from + 1, line.from + #line.text)))
  local found
  for _, a in ipairs(attrsIn(text)) do
    if a.key == key then found = a end
  end
  local from, to, piece
  if found then
    if keep and found.value ~= "" then value = found.value end
    from, to = line.from + found.from - 1, line.from + found.to
    piece = "[" .. key .. ": " .. value .. "]"
  else
    from, to = last - #string.match(string.sub(page, line.from + 1, last), "%s*$"), last
    piece = " [" .. key .. ": " .. value .. "]"
  end
  editor.replaceRange(from, to, piece)
  local v = from + #piece - 1 - #value
  if keep then editor.setSelection(v, v + #value) else editor.moveCursor(from + #piece) end
end

slashCommand.define {
  name = "due",
  icon = "calendar",
  aliases = { "deadline" },
  group = "Throughline",
  priority = 60,
  description = "Due date on this task: [due: today]",
  run = function() attrSnippet("due", today(), true) end,
}
slashCommand.define {
  name = "scheduled",
  icon = "calendar-clock",
  aliases = { "start" },
  group = "Throughline",
  priority = 50,
  description = "Scheduled date on this task: [scheduled: today]",
  run = function() attrSnippet("scheduled", today(), true) end,
}
slashCommand.define {
  name = "repeat",
  icon = "repeat",
  aliases = { "recurring" },
  group = "Throughline",
  priority = 40,
  description = "Repeat this task when it is done: [repeat: weekly]",
  run = function() attrSnippet("repeat", "weekly", true) end,
}
slashCommand.define {
  name = "progress",
  icon = "percent",
  group = "Throughline",
  priority = 20,
  description = "Progress on this task, 0 to 100: [progress: ]",
  run = function() attrSnippet("progress", "", true) end,
}
slashCommand.define {
  name = "blocked",
  icon = "octagon-pause",
  aliases = { "waiting-on" },
  group = "Throughline",
  priority = 30,
  description = "Blocked by another task, chosen by its title",
  run = function()
    if not taskLineAtCursor() then return end
    local page = editor.getCurrentPage()
    local choice = pick("Blocked by which task?", openTaskRows(page))
    if not choice then return end
    attrSnippet("blockedBy", "[[" .. choice.page .. "]]", false)
  end,
}

-- Local helpers, for the unit tests in tests/. Built once when the file
-- loads; nothing here runs on a render or a tick.
tl._test = {
  escapePattern = escapePattern, attrSelector = attrSelector,
  folderSetting = folderSetting, splitLines = splitLines,
  dayNumber = dayNumber, isoOf = isoOf, addDays = addDays,
  weekStart = weekStart, daysAgo = daysAgo, ago = ago,
  minutesOf = minutesOf, fmtMinutes = fmtMinutes,
  taskLineIn = taskLineIn, linkTarget = linkTarget, attrsIn = attrsIn, taskEndIn = taskEndIn,
  frontmatterSet = frontmatterSet, focusSection = focusSection,
  blockAt = blockAt, subtaskBlocks = subtaskBlocks, appendToList = appendToList,
  byLinkedPage = byLinkedPage, indexedUpdates = indexedUpdates,
  showsClosed = showsClosed, widgetPage = widgetPage,
  facetsOf = facetsOf, facetIndex = facetIndex, filterCounts = filterCounts, filterCss = filterCss,
  encodeFilter = encodeFilter, decodeFilter = decodeFilter,
  facetClass = facetClass, titleMarkdown = titleMarkdown, focusData = focusData,
  cleanTasks = cleanTasks, projectData = projectData, isUnknownState = isUnknownState,
  subtasksByPage = subtasksByPage, taskProgress = taskProgress, listedOn = listedOn,
  dateChips = dateChips, focusFilters = focusFilters, shortDate = shortDate,
  isTaskPage = isTaskPage,
}
```

```space-style
/* priority: 10 */

/* How this stylesheet is laid out

   Tokens            colours and font as --tl-* variables, light and dark
   State icons       the task state icons, drawn in three places: the editor,
                     the widgets and projection links
   Project icons     Linear's project status shapes
   Widget chrome     chips, buttons, toolbars shared by all widgets
   Board, Projects overview, Focus list
   Task popover      the editing panel and its form
   Overflow          how long text is shortened or wrapped, everywhere
   Keyboard, touch and small screens */

/* ---- Tokens ---------------------------------------------------------------
   Neutrals and the accent are mixed out of the SilverBullet theme's own
   colours, so the widgets follow any theme and light/dark by themselves.
   Status colours are fixed, one set for light and one for dark. As text they
   have a hue of their own and take their lightness from the theme's background,
   so they stay readable (4.5:1) on a coloured one too. */
html {
  --tl-font: "Inter", "Inter Variable", var(--ui-font, system-ui, sans-serif);
  --tl-ink: var(--root-color);
  --tl-ink-2: color-mix(in srgb, var(--root-color) 85%, transparent);
  --tl-muted: color-mix(in srgb, var(--subtle-color) 70%, var(--root-color));
  --tl-line: color-mix(in srgb, var(--root-color) 10%, transparent);
  --tl-line-strong: color-mix(in srgb, var(--root-color) 19%, transparent);
  --tl-hover: color-mix(in srgb, var(--root-color) 6%, transparent);
  --tl-surface: var(--root-background-color); /* cards; raised in dark */
  --tl-surface-2: color-mix(in srgb, var(--root-color) 3%, var(--root-background-color)); /* what cards lie on */
  --tl-surface-hover: color-mix(in srgb, var(--root-color) 6%, var(--tl-surface)); /* controls that are raised themselves */
  --tl-accent: var(--ui-accent-color);
  --tl-accent-text: oklch(from var(--ui-accent-text-color) min(l, 0.46) c h); /* dark enough for a light background */
  --tl-accent-bg: color-mix(in srgb, var(--tl-accent) 8%, transparent);

  --tl-amber: #e3a008;
  --tl-blue: #4b8de8;
  --tl-green: #46a876;
  --tl-orange: #f08c3c;
  --tl-red: #e5484d;
  --tl-grey: color-mix(in srgb, var(--subtle-color) 72%, var(--root-background-color));
  --tl-amber-text: oklch(from var(--root-background-color) calc(l - 0.487) 0.09 83);
  --tl-green-text: oklch(from var(--root-background-color) calc(l - 0.532) 0.061 169);
  --tl-orange-text: oklch(from var(--root-background-color) calc(l - 0.496) 0.076 55);
  --tl-red-text: oklch(from var(--root-background-color) calc(l - 0.477) 0.143 20);

  --tl-shadow: 0 1px 1px rgba(16, 17, 20, 0.03), 0 2px 5px rgba(16, 17, 20, 0.05);
  --tl-shadow-lift: 0 2px 4px rgba(16, 17, 20, 0.06), 0 8px 24px rgba(16, 17, 20, 0.10);
}
html[data-sb-scheme="dark"] {
  --tl-surface: color-mix(in srgb, var(--root-color) 5%, var(--root-background-color));
  --tl-amber: #f0b429;
  --tl-blue: #6aa1ef;
  --tl-green: #4fbf87;
  --tl-orange: #f59e57;
  --tl-red: #f06a6e;
  --tl-accent-text: oklch(from var(--ui-accent-text-color) max(l, 0.72) c h); /* light enough for a dark background */
  --tl-amber-text: oklch(from var(--root-background-color) calc(l * 0.6 + 0.71) 0.123 86);
  --tl-green-text: oklch(from var(--root-background-color) calc(l * 0.6 + 0.655) 0.095 163);
  --tl-orange-text: oklch(from var(--root-background-color) calc(l * 0.6 + 0.689) 0.094 59);
  --tl-red-text: oklch(from var(--root-background-color) calc(l * 0.6 + 0.624) 0.113 17);
  --tl-shadow: 0 1px 2px rgba(0, 0, 0, 0.35);
  --tl-shadow-lift: 0 4px 18px rgba(0, 0, 0, 0.5);
}

/* ---- State icons ---------------------------------------------------------
   Four places draw a state: SilverBullet's own task (editor and query
   results, [data-task-state]), Throughline's widgets (.tl-icon), the rows of
   a Focus list (the row's class tl-s-<state>) and task projections (links
   with data-tl-state). The default custom states get
   icons; any other state keeps SilverBullet's text. */

/* SilverBullet's task: shrink the state word to a 1em box, hide brackets */
:is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"],
    [data-task-state="CANCELLED"], [data-task-state="BACKLOG"]) {
  display: inline-block;
  position: relative;
  width: 1em;
  height: 1em;
  overflow: hidden;
  text-indent: 0; /* list lines carry a negative hanging indent */
  color: transparent !important;
  vertical-align: -0.12em;
}
:is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"],
    [data-task-state="CANCELLED"], [data-task-state="BACKLOG"]) * {
  color: transparent !important; /* the editor nests a coloured span */
}
.sb-task-mark:has(+ :is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"], [data-task-state="CANCELLED"], [data-task-state="BACKLOG"])),
:is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"], [data-task-state="CANCELLED"], [data-task-state="BACKLOG"]) + .sb-task-mark,
.sb-atom:has(+ :is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"], [data-task-state="CANCELLED"], [data-task-state="BACKLOG"])),
:is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"], [data-task-state="CANCELLED"], [data-task-state="BACKLOG"]) + .sb-atom {
  display: none;
}

/* SilverBullet keeps room for the word. The icon needs what a checkbox does, 4
   columns; the rest goes from the slot, and from the indentation of the lines
   the text wraps to. Not where the word shows, see .sb-li-cursor below. */
#sb-main .cm-line:has([data-task-state="DOING"]) { --tl-spare: 5; }
#sb-main .cm-line:has([data-task-state="WAITING"], [data-task-state="BLOCKED"], [data-task-state="BACKLOG"]) { --tl-spare: 7; }
#sb-main .cm-line:has([data-task-state="CANCELLED"]) { --tl-spare: 9; }
#sb-main .cm-editor .cm-line:not(:has(.sb-li-cursor)):has(.sb-task-slot > :is([data-task-state="DOING"],
    [data-task-state="WAITING"], [data-task-state="BLOCKED"], [data-task-state="CANCELLED"], [data-task-state="BACKLOG"])) {
  --sb-indent: calc(var(--sb-list-indent, 0px) + var(--sb-quote-indent, 0px)
    + var(--sb-inline-comment-indent, 0px) - var(--tl-spare) * var(--editor-column));
}
#sb-main .cm-editor .cm-line:not(:has(.sb-li-cursor)) .sb-task-slot:has(> :is([data-task-state="DOING"],
    [data-task-state="WAITING"], [data-task-state="BLOCKED"], [data-task-state="CANCELLED"], [data-task-state="BACKLOG"])) {
  min-width: calc(4 * var(--editor-column));
}

/* the icon box, in all four places */
:is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"],
    [data-task-state="CANCELLED"], [data-task-state="BACKLOG"])::before,
.tl-icon,
.tl-task > .sb-nav-icon,
#sb-main a.sb-wiki-link[data-tl-state]::before {
  content: "";
  box-sizing: border-box;
  border-radius: 50%;
}
:is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"],
    [data-task-state="CANCELLED"], [data-task-state="BACKLOG"])::before {
  position: absolute;
  inset: 0.06em;
}
.tl-icon,
.tl-task > .sb-nav-icon {
  display: inline-block;
  flex: none;
  position: relative;
  width: 1.05em;
  height: 1.05em;
}
#sb-main a.sb-wiki-link[data-tl-state]::before {
  display: inline-block;
  width: 0.95em;
  height: 0.95em;
  margin-right: 0.35em;
  vertical-align: -0.13em;
  cursor: pointer;
}

/* planned and done: only widgets and projections need these; SilverBullet
   draws its own checkbox */
.tl-icon[data-tl-state="todo"],
.tl-s-todo > .sb-nav-icon,
#sb-main a.sb-wiki-link[data-tl-state="todo"]::before {
  border: 0.12em solid var(--tl-grey);
  border-radius: 0.24em;
}
.tl-icon[data-tl-state="done"],
.tl-s-done > .sb-nav-icon,
#sb-main a.sb-wiki-link[data-tl-state="done"]::before {
  border-radius: 0;
  background: var(--tl-accent); /* a filled square with the tick cut out */
  -webkit-mask: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Cmask id='m'%3E%3Crect width='16' height='16' rx='3.5' fill='white'/%3E%3Cpath d='M4 8.3l2.6 2.6L12 5.5' fill='none' stroke='black' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/mask%3E%3Crect width='16' height='16' rx='3.5' mask='url(%23m)'/%3E%3C/svg%3E") center / contain no-repeat;
          mask: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Cmask id='m'%3E%3Crect width='16' height='16' rx='3.5' fill='white'/%3E%3Cpath d='M4 8.3l2.6 2.6L12 5.5' fill='none' stroke='black' stroke-width='2' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/mask%3E%3Crect width='16' height='16' rx='3.5' mask='url(%23m)'/%3E%3C/svg%3E") center / contain no-repeat;
}

/* BACKLOG: a dashed circle */
[data-task-state="BACKLOG"]::before,
.tl-icon[data-tl-state="BACKLOG"],
.tl-s-BACKLOG > .sb-nav-icon,
#sb-main a.sb-wiki-link[data-tl-state="BACKLOG"]::before {
  border: 0.12em dashed var(--tl-grey);
}

/* DOING: a ring with a wedge filling clockwise from 12 o'clock */
[data-task-state="DOING"]::before,
.tl-icon[data-tl-state="DOING"],
.tl-s-DOING > .sb-nav-icon,
#sb-main a.sb-wiki-link[data-tl-state="DOING"]::before {
  border: 0.11em solid var(--tl-amber);
  padding: 0.09em;
  background: conic-gradient(from 0deg, var(--tl-amber) 0 37.5%, transparent 37.5% 100%) content-box;
}

/* WAITING: a clock */
[data-task-state="WAITING"]::before,
.tl-icon[data-tl-state="WAITING"],
.tl-s-WAITING > .sb-nav-icon,
#sb-main a.sb-wiki-link[data-tl-state="WAITING"]::before {
  border-radius: 0;
  background: var(--tl-blue);
  -webkit-mask: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Ccircle cx='8' cy='8' r='6.4' fill='none' stroke='black' stroke-width='1.7'/%3E%3Cpath d='M8 4.2V8l2.7 1.7' fill='none' stroke='black' stroke-width='1.6' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/svg%3E") center / contain no-repeat;
          mask: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Ccircle cx='8' cy='8' r='6.4' fill='none' stroke='black' stroke-width='1.7'/%3E%3Cpath d='M8 4.2V8l2.7 1.7' fill='none' stroke='black' stroke-width='1.6' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/svg%3E") center / contain no-repeat;
}
[data-task-state="WAITING"]::before { inset: 0; }

/* BLOCKED: a traffic cone */
[data-task-state="BLOCKED"]::before,
.tl-icon[data-tl-state="BLOCKED"],
.tl-s-BLOCKED > .sb-nav-icon,
#sb-main a.sb-wiki-link[data-tl-state="BLOCKED"]::before {
  border-radius: 0;
  background: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Cpath d='M6.6 1.4h2.8l3.1 11.6h-9z' fill='%23f76707'/%3E%3Cpath d='M5.59 5h4.82l.52 2H5.07zM4.54 9h6.92l.52 2H4.02z' fill='%23fff'/%3E%3Crect x='1.6' y='12.9' width='12.8' height='2.1' rx='.7' fill='%23d9480f'/%3E%3C/svg%3E") center / contain no-repeat;
}
[data-task-state="BLOCKED"]::before { inset: 0; }

/* CANCELLED: a no-parking sign, thick ring with a 40 degree slash */
[data-task-state="CANCELLED"]::before,
.tl-icon[data-tl-state="CANCELLED"],
.tl-s-CANCELLED > .sb-nav-icon,
#sb-main a.sb-wiki-link[data-tl-state="CANCELLED"]::before {
  border-radius: 0;
  background: var(--tl-muted);
  -webkit-mask: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Ccircle cx='8' cy='8' r='6.2' fill='none' stroke='black' stroke-width='2.4'/%3E%3Cline x1='3.25' y1='4.01' x2='12.75' y2='11.99' stroke='black' stroke-width='2.4'/%3E%3C/svg%3E") center / contain no-repeat;
          mask: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Ccircle cx='8' cy='8' r='6.2' fill='none' stroke='black' stroke-width='2.4'/%3E%3Cline x1='3.25' y1='4.01' x2='12.75' y2='11.99' stroke='black' stroke-width='2.4'/%3E%3C/svg%3E") center / contain no-repeat;
}
[data-task-state="CANCELLED"]::before { inset: 0; }

/* A state without an icon of its own: a projection shows its name as a small
   label; a widget shows a plain ring, since its row or card names it. */
#sb-main a.sb-wiki-link[data-tl-state]:not([data-tl-state="todo"], [data-tl-state="done"],
    [data-tl-state="DOING"], [data-tl-state="WAITING"], [data-tl-state="BLOCKED"],
    [data-tl-state="CANCELLED"], [data-tl-state="BACKLOG"])::before {
  content: attr(data-tl-state);
  width: auto;
  height: auto;
  text-indent: 0; /* list lines carry a negative hanging indent */
  white-space: nowrap;
  border-radius: 0.6em;
  padding: 0 0.4em;
  font-size: 0.62em;
  font-weight: 650;
  line-height: 1.55;
  vertical-align: 0.15em;
  color: var(--root-background-color);
  background: var(--tl-muted);
}
.tl-icon:not([data-tl-state="todo"], [data-tl-state="done"], [data-tl-state="DOING"],
    [data-tl-state="WAITING"], [data-tl-state="BLOCKED"], [data-tl-state="CANCELLED"],
    [data-tl-state="BACKLOG"]),
.tl-s-other > .sb-nav-icon {
  border: 0.12em solid var(--tl-muted);
}

/* closed tasks: grey text (SilverBullet already strikes it) */
.cm-line:has([data-task-state="CANCELLED"]) .cm-task-checked { color: var(--tl-muted); }
#sb-main a.sb-wiki-link:is([data-tl-state="CANCELLED"], [data-tl-state="done"]) {
  text-decoration: line-through;
  opacity: 0.9;
}

/* Everything is plain text. With the cursor at the line's list marker, in a
   numbered list always (SilverBullet marks both with .sb-li-cursor), the state
   shows as its text again, brackets and all. */
.cm-line:has(.sb-li-cursor) :is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"],
    [data-task-state="CANCELLED"], [data-task-state="BACKLOG"]) {
  display: inline;
  width: auto;
  height: auto;
  overflow: visible;
  color: inherit !important;
}
.cm-line:has(.sb-li-cursor) :is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"],
    [data-task-state="CANCELLED"], [data-task-state="BACKLOG"]) * {
  color: inherit !important;
}
.cm-line:has(.sb-li-cursor) :is([data-task-state="DOING"], [data-task-state="WAITING"], [data-task-state="BLOCKED"],
    [data-task-state="CANCELLED"], [data-task-state="BACKLOG"])::before {
  content: none;
}
.cm-line:has(.sb-li-cursor) .sb-atom { display: inline !important; }

/* SilverBullet's own state menu (the ▾ after a state) is not used, and a
   click on a state places the cursor instead of cycling it (tl.onLinkClick):
   type the state, or use the task page's Edit task button or the panel. */
.sb-task-dropdown { display: none !important; }
#sb-main .cm-line [data-task-state] { cursor: text; }

/* ---- Project status icons (Linear's shapes) ----------------------------- */
.tl-picon {
  display: inline-block;
  flex: none;
  box-sizing: border-box;
  width: 1em;
  height: 1em;
  border-radius: 50%;
  position: relative;
}
.tl-picon[data-cat="backlog"]   { border: 0.12em dashed var(--tl-grey); }
.tl-picon[data-cat="planned"]   { border: 0.12em solid var(--tl-grey); }
.tl-picon[data-cat="started"]   {
  border: 0.12em solid var(--tl-amber);
  padding: 0.1em;
  background: conic-gradient(var(--tl-amber) 0 50%, transparent 50% 100%) content-box;
}
.tl-picon[data-cat="paused"]    {
  border: 0.12em solid var(--tl-grey);
  background: linear-gradient(90deg, transparent 30%, var(--tl-grey) 30% 43%, transparent 43% 57%, var(--tl-grey) 57% 70%, transparent 70%) center / 100% 46% no-repeat;
}
.tl-picon[data-cat="completed"] {
  background: var(--tl-accent);
  -webkit-mask: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Cmask id='m'%3E%3Ccircle cx='8' cy='8' r='8' fill='white'/%3E%3Cpath d='M4.6 8.2l2.3 2.3L11.4 6' fill='none' stroke='black' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/mask%3E%3Ccircle cx='8' cy='8' r='8' mask='url(%23m)'/%3E%3C/svg%3E") center / contain no-repeat;
          mask: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Cmask id='m'%3E%3Ccircle cx='8' cy='8' r='8' fill='white'/%3E%3Cpath d='M4.6 8.2l2.3 2.3L11.4 6' fill='none' stroke='black' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/mask%3E%3Ccircle cx='8' cy='8' r='8' mask='url(%23m)'/%3E%3C/svg%3E") center / contain no-repeat;
}
.tl-picon[data-cat="canceled"]  {
  background: var(--tl-grey);
  -webkit-mask: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Cmask id='m'%3E%3Ccircle cx='8' cy='8' r='8' fill='white'/%3E%3Cpath d='M5.5 5.5l5 5M10.5 5.5l-5 5' stroke='black' stroke-width='1.8' stroke-linecap='round'/%3E%3C/mask%3E%3Ccircle cx='8' cy='8' r='8' mask='url(%23m)'/%3E%3C/svg%3E") center / contain no-repeat;
          mask: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Cmask id='m'%3E%3Ccircle cx='8' cy='8' r='8' fill='white'/%3E%3Cpath d='M5.5 5.5l5 5M10.5 5.5l-5 5' stroke='black' stroke-width='1.8' stroke-linecap='round'/%3E%3C/mask%3E%3Ccircle cx='8' cy='8' r='8' mask='url(%23m)'/%3E%3C/svg%3E") center / contain no-repeat;
}

/* ---- Shared widget chrome ----------------------------------------------- */
:is(.tl-board, .tl-projects, .tl-focus) {
  font-family: var(--tl-font);
  font-size: 13px;
  line-height: 1.4;
  color: var(--tl-ink);
  -webkit-font-smoothing: antialiased;
}
/* they have the focus after a click on an empty part (see WIDGETS); the
   keyboard does not stop there, so there is no ring to show */
:is(.tl-board, .tl-projects, .tl-focus):focus { outline: none; }
:is(.tl-board, .tl-projects, .tl-focus, .tl-pop, .tl-taskbar) p { margin: 0; display: inline; }
:is(.tl-board, .tl-projects, .tl-focus) :is(button, select, option) { font-family: var(--tl-font) !important; }
.tl-count {
  color: var(--tl-muted);
  font-weight: 500;
  font-variant-numeric: tabular-nums;
}
/* A chip is a word with an icon: quiet, so a list of them stays readable.
   Only the two that ask for attention, overdue and today, are tinted pills. */
.tl-chip {
  display: inline-flex;
  align-items: center;
  gap: 0.3em;
  font-size: 12px;
  line-height: 18px;
  color: var(--tl-muted);
  border-radius: 999px;
  white-space: nowrap;
}
.tl-overdue { color: var(--tl-red-text); background: color-mix(in srgb, var(--tl-red) 12%, transparent); padding: 0 7px; font-weight: 550; }
.tl-today { color: var(--tl-amber-text); background: color-mix(in srgb, var(--tl-amber) 14%, transparent); padding: 0 7px; font-weight: 550; }
/* a date or progress that cannot be read, as it is written; its tooltip says why */
.tl-odd { text-decoration: underline wavy var(--tl-red-text); text-underline-offset: 2px; }
/* the icons of the date and blocked-by chips, in the chip's own colour */
:is(.tl-d-due, .tl-d-scheduled, .tl-blocked, .tl-c-completed, .tl-c-cancelled, .tl-repeat)::before {
  content: "";
  flex: none;
  width: 1em;
  height: 1em;
  background: currentColor;
  -webkit-mask: var(--tl-i) center / contain no-repeat;
          mask: var(--tl-i) center / contain no-repeat;
}
.tl-d-due { --tl-i: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Cpath d='M3.5 14.2V2.6M3.5 3.2h8.6l-2 2.7 2 2.7H3.5' fill='none' stroke='black' stroke-width='1.6' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/svg%3E"); }
.tl-d-scheduled { --tl-i: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Crect x='2.3' y='3.4' width='11.4' height='10.2' rx='2.2' fill='none' stroke='black' stroke-width='1.5'/%3E%3Cpath d='M2.6 6.9h10.8M5.4 1.9v2.6M10.6 1.9v2.6' fill='none' stroke='black' stroke-width='1.5' stroke-linecap='round'/%3E%3C/svg%3E"); }
.tl-blocked { --tl-i: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 16 16'%3E%3Ccircle cx='8' cy='8' r='5.9' fill='none' stroke='black' stroke-width='1.6'/%3E%3Cpath d='M3.9 12.1l8.2-8.2' stroke='black' stroke-width='1.6'/%3E%3C/svg%3E"); }
.tl-c-completed { --tl-i: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'%3E%3Ccircle cx='12' cy='12' r='10'/%3E%3Cpath d='m9 12 2 2 4-4'/%3E%3C/svg%3E"); } /* Lucide circle-check */
.tl-repeat { --tl-i: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='m17 2 4 4-4 4M3 11v-1a4 4 0 0 1 4-4h14M7 22l-4-4 4-4M21 13v1a4 4 0 0 1-4 4H3'/%3E%3C/svg%3E"); } /* Lucide repeat */
.tl-c-cancelled { --tl-i: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='black' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'%3E%3Ccircle cx='12' cy='12' r='10'/%3E%3Cpath d='m15 9-6 6M9 9l6 6'/%3E%3C/svg%3E"); } /* Lucide circle-x */
.tl-button {
  font: inherit;
  font-size: 12px;
  font-weight: 500;
  color: var(--tl-ink-2);
  border: 1px solid var(--tl-line-strong);
  background: var(--tl-surface);
  border-radius: 6px;
  padding: 3px 10px;
  cursor: pointer;
  box-shadow: 0 1px 1px rgba(0, 0, 0, 0.03);
}
.tl-button:hover { background: var(--tl-surface-hover); }
.tl-ghost { border-color: transparent; background: transparent; box-shadow: none; color: var(--tl-muted); }
.tl-ghost:hover { background: var(--tl-hover); color: var(--tl-ink); }
.tl-delete, .tl-delete:hover { color: var(--tl-red-text); }
/* the browser's own colours show a grey strip in a coloured dark theme */
:is(.tl-board, .tl-pop) { scrollbar-color: var(--tl-grey) transparent; }
.tl-hide { display: none !important; }
.tl-spacer { flex: 1; }
.tl-actions { display: flex; gap: 6px; margin-top: 10px; }

/* toolbars above the overview and the Focus list */
:is(.tl-ptoolbar, .tl-ftoolbar) {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 2px 2px 10px;
}
/* one group, so in a narrow window they wrap together */
.tl-ptoolbar-buttons { display: flex; align-items: center; gap: 8px; margin-left: auto; }
.tl-ptoolbar-title { font-size: 14px; font-weight: 600; letter-spacing: -0.01em; }
.tl-ptoolbar-count {
  font-size: 12px;
  color: var(--tl-muted);
  background: var(--tl-hover);
  border-radius: 999px;
  padding: 0 7px;
  font-variant-numeric: tabular-nums;
}

/* ---- Board -------------------------------------------------------------- */
.tl-board {
  position: relative;
  display: grid;
  grid-auto-flow: column;
  grid-auto-columns: minmax(13em, 1fr);
  gap: 10px;
  overflow-x: auto;
  padding: 2px 0 10px;
}
/* On a page the board breaks out of the text column: it wants width, prose does
   not. cqw is a share of the editor (#sb-editor), so an open sidebar counts. The
   element SilverBullet puts the board in does that, and the board fills it:
   SilverBullet's handle for the widget (the three dots) goes to the left of that
   element, so it stays clear of the first column. In a page embedded in another
   the board stays in the text column, as the embed cuts off what is outside. */
#sb-main .cm-editor .sb-lua-directive-block:has(> div > .content > .tl-board) {
  --tl-board-width: min(96cqw, 1200px, 100cqw - 16px); /* cqw counts the scroll bar in */
  margin-inline: calc((100% - var(--tl-board-width)) / 2);
}
@media (hover: hover) {
  /* room for the handle in a narrow window; SilverBullet's own wide tables
     leave the same */
  #sb-main .cm-editor .sb-lua-directive-block:has(> div > .content > .tl-board) {
    --tl-board-width: min(96cqw, 1200px, 100cqw - 56px);
  }
}
.tl-col {
  background: var(--tl-surface-2);
  border: 1px solid var(--tl-line);
  border-radius: 10px;
  padding: 8px;
  min-height: 6em;
}
.tl-col-head {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 13px;
  font-weight: 550;
  color: var(--tl-ink-2);
  padding: 2px 4px 10px;
}
.tl-col-head .tl-icon { font-size: 13px; }
.tl-fold-head {
  list-style: none;
  cursor: pointer;
  color: var(--tl-muted);
  font-size: 12px;
  padding: 5px 8px;
  border: 1px dashed var(--tl-line-strong);
  border-radius: 6px;
  text-align: center;
  margin-bottom: 8px;
}
.tl-fold-head::-webkit-details-marker { display: none; }
.tl-cards { display: flex; flex-direction: column; gap: 6px; min-height: 2em; }
.tl-card {
  background: var(--tl-surface);
  border: 1px solid var(--tl-line);
  border-radius: 8px;
  box-shadow: var(--tl-shadow);
  cursor: grab;
  transition: border-color 0.12s, box-shadow 0.12s;
}
.tl-card:hover { border-color: var(--tl-line-strong); }
.tl-card[open] { box-shadow: var(--tl-shadow-lift); }
.tl-dragging { opacity: 0.35; }
.tl-drop-marker {
  height: 2px;
  margin: -1px 2px;
  border-radius: 2px;
  background: var(--tl-accent);
  box-shadow: 0 0 0 3px color-mix(in srgb, var(--tl-accent) 18%, transparent);
}
.tl-card-head {
  list-style: none;
  display: grid;
  grid-template-columns: 1.05em 1fr;
  column-gap: 8px;
  row-gap: 6px;
  padding: 10px 10px 9px;
  cursor: pointer;
}
.tl-card-head::-webkit-details-marker { display: none; }
.tl-card-head .tl-icon { margin-top: 0.12em; }
.tl-title { font-weight: 500; color: var(--tl-ink); }
.tl-col-closed .tl-title { text-decoration: line-through; color: var(--tl-muted); }
.tl-chips { grid-column: 2; display: flex; flex-wrap: wrap; gap: 4px; }
.tl-chips:empty { display: none; } /* else the gap above it stays */
.tl-card-body {
  border-top: 1px solid var(--tl-line);
  padding: 8px 12px 10px;
  container: tl-card / inline-size;
}

/* Hide backlog, in the To do column's header on every board. While backlog
   cards are hidden it reads "Show backlog (n)". */
.tl-bl-toggle {
  margin-left: auto;
  font: inherit;
  font-size: 11px;
  color: var(--tl-muted);
  background: transparent;
  border: none;
  padding: 0 2px;
  cursor: pointer;
}
.tl-bl-toggle:hover { color: var(--tl-ink); }
.tl-bl-toggle .tl-bl-show { display: none; }
.tl-hide-backlog .tl-bl-toggle .tl-bl-hide { display: none; }
.tl-hide-backlog .tl-bl-toggle .tl-bl-show { display: inline; }
.tl-hide-backlog .tl-bl-toggle::after { content: " (" attr(data-n) ")"; }
.tl-hide-backlog .tl-card[data-cat="backlog"] { display: none; }

/* New task, at the end of the To do column */
.tl-newtask {
  display: block;
  width: 100%;
  margin-top: 6px;
  padding: 6px 10px;
  font: inherit;
  font-size: 12px;
  text-align: left;
  color: var(--tl-muted);
  background: transparent;
  border: 1px dashed var(--tl-line-strong);
  border-radius: 8px;
  cursor: pointer;
}
.tl-newtask::before { content: "+ "; }
.tl-newtask:hover { color: var(--tl-ink); border-color: var(--tl-muted); }
/* Tasks the project page does not list: a line of text under the board */
.tl-board > .tl-col { grid-row: 1; }
.tl-unlisted {
  grid-row: 2;
  grid-column: 1;
  justify-self: start;
  padding: 2px 4px;
  font: inherit;
  font-size: 12px;
  text-align: left;
  color: var(--tl-muted);
  background: transparent;
  border: none;
  cursor: pointer;
}
.tl-unlisted[hidden] { display: none; }
.tl-unlisted-add { margin-left: 0.25em; text-decoration: underline; text-underline-offset: 2px; }
.tl-unlisted:hover { color: var(--tl-ink); }
/* a column with no cards says so, and shows where a card can be dropped */
.tl-col:not(.tl-col-closed) .tl-cards:empty::after {
  content: "No tasks";
  display: block;
  padding: 12px 0;
  font-size: 12px;
  text-align: center;
  color: var(--tl-muted);
  border: 1px dashed var(--tl-line);
  border-radius: 8px;
}

/* SilverBullet draws a border round the element holding a widget; hide it for
   Throughline's widgets. The selectors match SilverBullet's own, to win over
   it. */
#sb-main .cm-editor .sb-lua-directive-block:has(> div > .content > :is(.tl-board, .tl-projects), .tl-focus),
#sb-main .cm-editor .sb-lua-directive-block.tl-focus-box {
  border-color: transparent;
}
/* While a page loads the element is empty and nothing tells whose widget it
   is, so no widget gets a border until it is drawn. SilverBullet marks the
   wait with a min-height or, for a live widget, aria-busy; a widget that stays
   empty has neither and keeps its border. */
#sb-main .cm-editor .sb-lua-directive-block:is([style*="min-height"]:empty,
    :has(> div > .content > .sb-inline-view:empty),
    :has(> div > .content > .sb-inline-view > [aria-busy="true"]:empty)) {
  border-color: transparent;
}
/* SilverBullet lets a widget scroll in its element, which would cut off the
   focus rings and shadows at the edges */
#sb-main .cm-editor .sb-lua-directive-block > div > .content:has(> :is(.tl-board, .tl-projects), > .sb-inline-view > .sb-inline-view-body > .sb-nav-content > .tl-focus) { overflow: visible; }
/* a library such as AdvancedPanelControl makes the line's widget wrapper scroll
   too, which would cut both sides off a board wider than the text column */
#sb-main .cm-editor .sb-lua-wrapper:has(> .sb-lua-directive-block > div > .content > .tl-board) { overflow: visible; }
/* on a touch screen it puts a menu button on the widget's corner, where the
   board and the overview have buttons of their own */
#sb-main .cm-editor .sb-lua-directive-block > div:has(> .content > :is(.tl-board, .tl-projects)) > .sb-widget-menu-bar { display: none; }

/* ---- Projects overview -------------------------------------------------- */
.tl-projects { padding: 2px 0 8px; }
.tl-toggle-closed {
  font: inherit;
  font-size: 12px;
  color: var(--tl-muted);
  background: transparent;
  border: 1px solid var(--tl-line);
  border-radius: 6px;
  padding: 3px 9px;
  cursor: pointer;
}
.tl-toggle-closed:hover { background: var(--tl-hover); color: var(--tl-ink); }
.tl-toggle-closed::after { content: " (" attr(data-n) ")"; }
.tl-toggle-closed[data-n="0"] { display: none; }
.tl-when-shown { display: none; }
.tl-show-closed .tl-when-shown { display: inline; }
.tl-show-closed .tl-when-hidden { display: none; }
.tl-psection { margin-bottom: 16px; }
.tl-psection.tl-empty { display: none; }
.tl-psection-closed { display: none; }
.tl-show-closed .tl-psection-closed:not(.tl-empty) { display: block; }
.tl-psection-head {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 13px;
  font-weight: 550;
  color: var(--tl-ink-2);
  padding: 6px 4px;
  margin-bottom: 6px;
  border-bottom: 1px solid var(--tl-line);
}
.tl-pgrid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(260px, 1fr));
  gap: 10px;
  align-items: start;
}
.tl-pcard {
  background: var(--tl-surface);
  border: 1px solid var(--tl-line);
  border-radius: 10px;
  box-shadow: var(--tl-shadow);
  transition: border-color 0.12s, box-shadow 0.12s;
}
.tl-pcard:hover { border-color: var(--tl-line-strong); }
.tl-pcard[open] { box-shadow: var(--tl-shadow-lift); grid-column: span 2; }
@media (max-width: 640px) { .tl-pcard[open] { grid-column: auto; } }
.tl-pcard-head {
  list-style: none;
  display: flex;
  flex-direction: column;
  gap: 10px;
  padding: 12px 14px;
  cursor: pointer;
}
.tl-pcard-head::-webkit-details-marker { display: none; }
.tl-pcard-top { display: flex; align-items: center; gap: 9px; }
.tl-pname {
  font-size: 14px;
  font-weight: 600;
  letter-spacing: -0.01em;
  color: var(--tl-ink) !important;
  text-decoration: none !important;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.tl-pname:hover { text-decoration: underline !important; text-underline-offset: 2px; }
.tl-chev {
  margin-left: auto;
  color: var(--tl-muted);
  font-size: 11px;
  transition: transform 0.15s;
  padding: 2px 4px;
  border-radius: 4px;
}
.tl-pcard-head:hover .tl-chev { color: var(--tl-ink); background: var(--tl-hover); }
.tl-pcard[open] .tl-chev { transform: rotate(180deg); }
.tl-pcard-line { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.tl-pcard-counts { display: flex; gap: 12px; flex-wrap: wrap; }
.tl-ccount {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  font-size: 12px;
  color: var(--tl-ink-2);
  font-variant-numeric: tabular-nums;
}
.tl-ccount .tl-icon { font-size: 12px; }
.tl-ccount.tl-zero { color: var(--tl-muted); }
.tl-ccount.tl-zero .tl-icon { opacity: 0.45; }

/* health: Linear's on track / at risk / off track */
.tl-health {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 12px;
  font-weight: 500;
  line-height: 20px;
  padding: 0 8px 0 6px;
  border-radius: 999px;
  border: 1px solid var(--tl-line);
  color: var(--tl-ink-2);
  white-space: nowrap;
}
.tl-health-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--tl-grey);
  box-sizing: border-box;
}
.tl-health[data-health="on-track"] .tl-health-dot { background: var(--tl-green); }
.tl-health[data-health="at-risk"] .tl-health-dot { background: var(--tl-orange); }
.tl-health[data-health="off-track"] .tl-health-dot { background: var(--tl-red); }
.tl-health[data-health="on-track"] { color: var(--tl-green-text); }
.tl-health[data-health="at-risk"] { color: var(--tl-orange-text); }
.tl-health[data-health="off-track"] { color: var(--tl-red-text); }
.tl-health[data-health="none"], .tl-health[data-health="missing"] { color: var(--tl-muted); }
.tl-health[data-health="missing"] .tl-health-dot { background: transparent; border: 1.5px dashed var(--tl-grey); }
.tl-health.tl-stale { border-style: dashed; }
.tl-health.tl-stale .tl-health-dot { background: transparent; border: 1.5px solid currentColor; }

/* progress ring */
.tl-progress {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  font-size: 12px;
  color: var(--tl-muted);
  font-variant-numeric: tabular-nums;
}
.tl-ring {
  width: 12px;
  height: 12px;
  border-radius: 50%;
  background: conic-gradient(var(--tl-accent) calc(var(--tl-pct) * 1%), var(--tl-line-strong) 0);
  /* the hole is cut out, so the ring sits on any background */
  -webkit-mask: radial-gradient(closest-side, transparent 60%, #000 64%);
          mask: radial-gradient(closest-side, transparent 60%, #000 64%);
}

/* the expanded card: a stats sheet */
.tl-pcard-body {
  border-top: 1px solid var(--tl-line);
  padding: 12px 14px 14px;
  cursor: default;
}
.tl-update {
  background: var(--tl-surface-2);
  border: 1px solid var(--tl-line);
  border-radius: 8px;
  padding: 10px 12px;
  margin-bottom: 12px;
}
.tl-update-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 6px; }
.tl-update-date { font-size: 12px; color: var(--tl-muted); }
.tl-update-text { color: var(--tl-ink-2); }
.tl-update-text p { display: block; margin: 0.2em 0; }
.tl-update-empty { color: var(--tl-muted); font-size: 12px; }
.tl-stats {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(150px, 1fr));
  border: 1px solid var(--tl-line);
  border-radius: 8px;
  overflow: hidden;
}
/* hairlines between cells; the outer border hides the ones on the edge */
.tl-stat {
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding: 8px 10px;
  min-width: 0;
  box-shadow: 1px 0 0 var(--tl-line), 0 1px 0 var(--tl-line);
}
.tl-stat-label { font-size: 11px; color: var(--tl-muted); text-transform: none; }
.tl-stat-value {
  font-size: 13px;
  font-weight: 550;
  color: var(--tl-ink);
  font-variant-numeric: tabular-nums;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.tl-stat.tl-bad .tl-stat-value { color: var(--tl-red-text); }
.tl-pstatus {
  font: inherit;
  font-size: 13px;
  font-weight: 550;
  color: var(--tl-ink);
  background: transparent;
  border: 1px solid var(--tl-line);
  border-radius: 6px;
  padding: 1px 4px;
  margin-left: -5px;
  cursor: pointer;
}

/* ---- Focus list --------------------------------------------------------- */
.tl-focus { margin: 4px 0 12px; container: tl-focus / inline-size; }
.tl-filterbar {
  min-height: 24px; /* it is filled when the tasks are there */
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  align-items: center;
  margin-bottom: 10px;
}
/* the filters are the browser's own dropdowns, drawn as quiet pills with one
   chevron; a filter that is set takes the accent colour */
.tl-filter {
  -webkit-appearance: none;
          appearance: none;
  font: inherit;
  font-size: 12px;
  line-height: 18px;
  color: var(--tl-ink-2);
  /* the chevron, in two strokes: an image could not take the theme's colour */
  background:
    linear-gradient(45deg, transparent 43%, var(--tl-muted) 43% 60%, transparent 60%) right 12px center / 4px 4px no-repeat,
    linear-gradient(-45deg, transparent 43%, var(--tl-muted) 43% 60%, transparent 60%) right 8px center / 4px 4px no-repeat,
    var(--tl-surface);
  border: 1px solid var(--tl-line-strong);
  border-radius: 999px;
  padding: 2px 24px 2px 10px;
  cursor: pointer;
  max-width: 12em;
  text-overflow: ellipsis;
}
.tl-filter:hover { background-color: var(--tl-surface-hover); }
.tl-filter-on {
  border-color: var(--tl-accent);
  color: var(--tl-accent-text);
  background-color: var(--tl-accent-bg);
  font-weight: 550;
}
.tl-filter-on:hover { background-color: color-mix(in srgb, var(--tl-accent) 17%, transparent); }
/* Reset sits at the end of the bar, and only shows while a filter is set */
.tl-reset { margin-left: auto; visibility: hidden; }
.tl-filterbar:has(.tl-filter-on) .tl-reset { visibility: visible; }
.tl-focus-empty {
  color: var(--tl-muted);
  font-size: 13px;
  padding: 18px;
  text-align: center;
  border: 1px dashed var(--tl-line-strong);
  border-radius: 8px;
}
/* The list is SilverBullet's tree widget (.sb-tree) with Throughline's look:
   a section is a card, its folder row the card's head. The selectors are
   long to win over SilverBullet's own. */
/* until the rows are there, the space they had last time */
.tl-focus .sb-inline-view:not(:has(.sb-tree, .sb-nav-input:not(:placeholder-shown))) { min-height: var(--tl-tree-height, 0); }
/* the same for the whole element, from before the list is there until a moment
   after its rows are */
#sb-main .cm-editor .tl-focus-box { box-sizing: border-box; min-height: var(--tl-focus-height); }
.tl-focus-box .tl-focus .sb-inline-view { min-height: 0 !important; }
#sb-main .tl-focus .sb-inline-view > .sb-inline-view-body { padding: 0; min-height: 0; }
/* the find box, which SilverBullet draws above the rows: on the line of the title */
.tl-focus { position: relative; }
#sb-main .tl-focus .sb-inline-view-header {
  position: absolute;
  top: 0;
  right: 0;
  width: min(220px, 50%);
  padding: 0;
  border: none;
  background: none;
}
#sb-main .tl-focus .sb-inline-view-header .sb-nav-header-row { padding: 0; }
#sb-main .tl-focus .sb-inline-view-header .sb-nav-input {
  width: 100%;
  box-sizing: border-box;
  font-family: var(--tl-font);
  font-size: 12px;
  line-height: 18px;
  color: var(--tl-ink);
  background: var(--tl-surface);
  border: 1px solid var(--tl-line-strong);
  border-radius: 999px;
  padding: 2px 10px;
}
#sb-main .tl-focus .sb-inline-view-header .sb-nav-input::placeholder { color: var(--tl-muted); opacity: 1; }
/* as wide as the text and the overview */
#sb-main .sb-inline-view-body:has(> .sb-nav-content > .tl-focus) { padding-inline: 0; }
#sb-main .tl-focus .sb-inline-view-body .sb-tree > .sb-treeitem {
  border: 1px solid var(--tl-line);
  border-radius: 8px;
  margin-bottom: 8px;
  overflow: hidden;
  background: var(--tl-surface);
}
#sb-main .tl-focus .sb-inline-view-body .sb-nav-row {
  contain-intrinsic-height: auto 35px; /* until SilverBullet lays the row out: 36px with its line */
  flex-wrap: nowrap;
  gap: 10px;
  min-height: 36px;
  padding: 0 8px 0 12px !important; /* over the tree's inline indent */
  border-radius: 0;
  font-size: 13px;
  color: var(--tl-ink);
  cursor: pointer;
}
#sb-main .tl-focus .sb-inline-view-body .sb-nav-row:hover { background: var(--tl-hover); }
#sb-main .tl-focus .sb-inline-view-body .tl-sec {
  gap: 8px;
  min-height: 34px;
  contain-intrinsic-height: auto 34px;
  background: var(--tl-surface-2);
  font-weight: 550;
  color: var(--tl-ink-2);
}
#sb-main .tl-focus .sb-inline-view-body .tl-sec:hover { background: var(--tl-surface-hover); }
/* what the look has no use for */
.tl-focus .tl-sec > .sb-nav-icon,
.tl-focus .tl-sec > .sb-row-actions,
.tl-focus .tl-task > .sb-nav-chevron-spacer { display: none; }
.tl-focus .tl-sec-overdue > .sb-nav-primary { color: var(--tl-red-text); }
/* a section's count: the number comes from the list's own style sheet */
.tl-focus .tl-sec > .sb-nav-primary::after {
  margin-left: 8px;
  font-weight: 450;
  color: var(--tl-muted);
  font-variant-numeric: tabular-nums;
}
.tl-focus .tl-task { border-top: 1px solid var(--tl-line); }
.tl-focus .tl-task > .sb-nav-icon { font-size: 13px; margin: 0; color: inherit; }
/* the icon is small; its click area is not */
.tl-focus .tl-task > .sb-nav-icon::after { content: ""; position: absolute; inset: -10px; }
/* the ⋯ menu keeps a narrow column at the right edge */
#sb-main .tl-focus .tl-task > .sb-row-actions { margin: 0 0 0 -6px; }
.tl-focus .tl-row-closed > .sb-nav-primary { text-decoration: line-through; color: var(--tl-muted); }
/* ==text== in a title: the look of SilverBullet's highlight on a page, not
   that of a search match */
.tl-focus .tl-task > .sb-nav-primary mark {
  background-color: var(--editor-highlight-background-color);
  color: inherit;
  font-weight: inherit;
  border-radius: 3px;
  padding: 0 2px;
}
.tl-pchip::before {
  content: "";
  display: inline-block;
  margin-right: 5px;
  vertical-align: 0.06em;
  width: 7px;
  height: 7px;
  border-radius: 2px;
  background: var(--tl-accent);
}

/* the same list in a panel beside the page: narrow */
.tl-focus-panel { margin: 0; white-space: normal; font-family: var(--tl-font); }
.tl-focus-panel .tl-filter-button { margin-left: auto; }
#sb-main .tl-focus-panel .tl-filterbar { flex-wrap: wrap; overflow: visible; }
/* at the top of the page SilverBullet gives rows a bullet, and the colour of links */
.tl-focus-panel .sb-treeitem::before { content: none !important; }
.sb-page-widget-body .tl-focus-panel :is(.tl-sec:not(.tl-sec-overdue), .tl-task) > .sb-nav-primary { color: inherit; }
.tl-focus-panel:not(.tl-filters-open) .tl-filterbar { display: none; }
#sb-main .tl-focus-panel .sb-inline-view-header { position: static; width: auto; margin-bottom: 8px; }

/* Throughline: Find task */
.tl-find-closed .sb-nav-primary { text-decoration: line-through; color: var(--tl-muted); }

/* ---- Task popover and attribute form ------------------------------------
   The popover opens from a projection's icon; the same form sits in an
   expanded board card. */

/* a projection's due date, after the link; red once past */
#sb-main a.sb-wiki-link[data-tl-due]::after {
  content: "⚑ " attr(data-tl-due);
  margin-left: 0.5em;
  font-size: 0.8em;
  color: var(--tl-muted);
  cursor: pointer;
}
#sb-main a.sb-wiki-link[data-tl-late]::after { color: var(--tl-red-text); font-weight: 600; }

.tl-pop {
  position: fixed;
  z-index: 1000;
  width: 340px;
  box-sizing: border-box;
  padding: 10px 12px;
  font-family: var(--tl-font);
  font-size: 13px;
  color: var(--tl-ink);
  background: var(--tl-surface);
  border: 1px solid var(--tl-line-strong);
  border-radius: 8px;
  box-shadow: var(--tl-shadow-lift);
  outline: none;
}
.tl-pop :is(button, input) { font-family: var(--tl-font) !important; }
.tl-pop-head { margin-bottom: 8px; }
.tl-pop-title { font-weight: 600; color: var(--tl-ink); text-decoration: none; }
.tl-pop-title:hover { text-decoration: underline; }
/* the states: an even grid of buttons, in the panel and in an open card */
.tl-pop-states {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(96px, 1fr));
  gap: 4px;
  margin-bottom: 10px;
}
.tl-pop-state {
  display: flex;
  align-items: center;
  gap: 6px;
  min-width: 0;
  font: inherit;
  font-size: 12px;
  line-height: 18px;
  text-align: left;
  color: var(--tl-ink-2);
  background: transparent;
  border: 1px solid var(--tl-line);
  border-radius: 6px;
  padding: 3px 8px;
  cursor: pointer;
}
.tl-pop-state:hover { background: var(--tl-hover); }
.tl-pop-state.tl-on {
  border-color: var(--tl-accent);
  color: var(--tl-accent-text);
  background: var(--tl-accent-bg);
  font-weight: 550;
}
.tl-pop-state .tl-icon { font-size: 12px; }
.tl-pop-foot { display: flex; align-items: center; gap: 6px; margin-top: 10px; }

.tl-attrs { display: flex; flex-direction: column; gap: 6px; margin-bottom: 8px; }
/* label, field, an optional extra, and the clear button in a column of its own */
.tl-attr {
  display: grid;
  grid-template-columns: 5.8em minmax(0, 1fr) auto 1.9em;
  align-items: center;
  gap: 4px 8px;
  font-size: 12px;
}
.tl-attr-label { color: var(--tl-muted); white-space: nowrap; }
.tl-date {
  font: inherit;
  color: var(--tl-ink);
  background: transparent;
  border: 1px solid var(--tl-line);
  border-radius: 6px;
  padding: 2px 6px;
}
/* the browser picks the track's shade by this colour: for one that is too close
   to a dark track, as many an accent is, it takes a white track */
.tl-range { accent-color: var(--tl-accent-text); }
.tl-attr > .tl-date { justify-self: start; }
.tl-attr > .tl-range { width: 100%; }
.tl-attr-value { color: var(--tl-muted); white-space: nowrap; font-variant-numeric: tabular-nums; }
/* as wide as its longest text, so the slider keeps its length while it is dragged */
.tl-range ~ .tl-attr-value::after { content: attr(data-longest); display: block; height: 0; overflow: hidden; visibility: hidden; }
/* in a card, "33% · subtasks" goes on two lines: more room for the slider */
.tl-card-body .tl-attr-auto { width: min-content; min-height: 2lh; line-height: 1.25; overflow-wrap: normal; word-break: normal; line-break: auto; }
.tl-attr-clear {
  font: inherit;
  font-size: 14px;
  line-height: 1;
  color: var(--tl-muted);
  background: transparent;
  border: none;
  border-radius: 4px;
  padding: 3px 0;
  grid-column: 4;
  cursor: pointer;
}
.tl-attr-clear:hover { color: var(--tl-red-text); }
/* in a card too narrow for one line per field, a field goes under its label:
   label and clear button first, then the field, and its extra after it */
@container tl-card (max-width: 235px) {
  .tl-attr { grid-template-columns: minmax(0, 1fr) auto 1.9em; gap: 2px 6px; }
  .tl-attr-label { grid-area: 1 / 1 / 2 / 3; }
  .tl-attr-clear { grid-area: 1 / 3; }
  .tl-attr > :is(.tl-date, .tl-range, .tl-blocker) { grid-row: 2; grid-column: 1; }
  .tl-attr > .tl-date { grid-column: 1 / 4; }
  .tl-attr > :is(.tl-range ~ .tl-attr-value, .tl-attr-pick) { grid-row: 2; grid-column: 2 / 4; }
}
.tl-attr-pick { white-space: nowrap; }
.tl-card-notes .tl-attrs { margin-bottom: 0; }
.tl-card-body .tl-actions { padding-top: 10px; border-top: 1px solid var(--tl-line); }
.tl-blocker { color: var(--tl-accent-text); cursor: pointer; text-decoration: underline; text-underline-offset: 2px; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.tl-blocker.tl-blocker-none { color: var(--tl-muted); cursor: default; text-decoration: none; }
:is(.tl-card-body, .tl-pop) .tl-blocker.tl-blocker-none { display: block; white-space: nowrap; }
.tl-attr-pick {
  font: inherit;
  font-size: 12px;
  color: var(--tl-accent-text);
  background: transparent;
  border: none;
  padding: 0 2px;
  cursor: pointer;
}
.tl-blocked { color: var(--tl-orange-text); }
.tl-unblocked { color: var(--tl-muted); text-decoration: line-through; }
.tl-tprog { gap: 4px; }

/* the Edit task bar at the top of a task page */
.tl-taskbar { display: flex; gap: 6px; padding: 2px 0 6px; font-family: var(--tl-font); }
.tl-taskbar .tl-button { font-family: var(--tl-font) !important; }

/* on project pages the board replaces SilverBullet's own task panels. The
   tag's class lands on the page name in the top bar (#sb-current-page), not
   on <body> as SilverBullet's docs say (3.0.1) */
body:has(#sb-current-page.tl-project-page) .sb-page-widget[data-view="std.linkedTasks"],
body:has(#sb-current-page.tl-project-page) .sb-page-widget[data-view="std.linkedMentions"] { display: none; }

/* ---- Overflow -------------------------------------------------------------
   Nothing may push out of its box. Two rules:
   - In collapsed views (a card's front, a Focus row, chips, column and section
     heads) one-line text ends in "…"; its title attribute holds the full text.
   - In expanded views (an open card, an open project card, the task panel)
     text wraps, so everything is visible. Long words break anywhere. */
:is(.tl-board, .tl-projects, .tl-focus, .tl-pop) { overflow-wrap: anywhere; text-indent: 0; }
/* buttons under a card or a panel wrap onto a second line when narrow */
:is(.tl-actions, .tl-pop-foot, .tl-ptoolbar, .tl-ftoolbar) { flex-wrap: wrap; }
:is(.tl-board, .tl-projects, .tl-focus, .tl-pop) :is(img, video, table, pre) { max-width: 100%; }

/* chips: one line, shortened to fit */
.tl-chip { max-width: 100%; min-width: 0; overflow: hidden; }
.tl-chip > :not(.tl-ring, .tl-health-dot) { min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.tl-chips, .tl-pcard-line, .tl-pcard-counts { min-width: 0; max-width: 100%; }

/* card fronts: titles wrap, the grid never grows past the card */
.tl-card-head { grid-template-columns: 1.05em minmax(0, 1fr); }
.tl-card, .tl-col, .tl-cards, .tl-pcard, .tl-pcard-head, .tl-pcard-top { min-width: 0; }
.tl-col-head, .tl-psection-head { min-width: 0; }
:is(.tl-col-title, .tl-psection-title) {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.tl-bl-toggle, .tl-count { flex: none; white-space: nowrap; }

/* Focus rows: the title gives way first, then the chips */
#sb-main .tl-focus .sb-inline-view-body .sb-nav-primary {
  flex: 1 1 0;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.tl-focus .sb-nav-trailing {
  display: flex;
  flex: 0 1 auto;
  flex-wrap: nowrap;
  align-items: center;
  gap: 6px;
  min-width: 0;
  max-width: 55%;
  height: auto;
  max-height: none;
  margin: 0;
  overflow: hidden;
}
.tl-focus .sb-nav-chip.tl-chip { flex: 0 1 auto; font-size: 12px; line-height: 18px; }
.tl-focus .sb-nav-chip:is(.tl-overdue, .tl-today) { padding: 0 7px; }
.tl-focus .sb-nav-chip.tl-chip:not(.tl-overdue, .tl-today) { padding: 0; font-weight: inherit; background: none; }
/* dates are short and matter most: they keep their size; project, page and
   blocked-by chips give way */
.tl-focus .sb-nav-chip.tl-chip:not(.tl-pchip, .tl-src, .tl-blocked) { flex: none; }
.tl-focus .sb-nav-chip.tl-chip:is(.tl-pchip, .tl-src, .tl-blocked) { display: block; text-overflow: ellipsis; }
.tl-focus .tl-blocked::before { display: inline-block; margin-right: 0.3em; vertical-align: -0.14em; }

/* task titles: at most two lines on a closed card (the title attribute holds
   the rest); in full, wrapping, once the card is open and in the task panel */
.tl-title {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
  line-clamp: 2;
  overflow: hidden;
}
.tl-card[open] .tl-title {
  display: inline;
  -webkit-line-clamp: unset;
  line-clamp: none;
  overflow: visible;
}

/* the blocking task in an open card or the task panel: at most three lines,
   the rest hidden; the link's title holds the full name */
:is(.tl-card-body, .tl-pop) .tl-blocker {
  display: -webkit-box;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 3;
  line-clamp: 3;
  overflow: hidden;
  white-space: normal;
}

/* expanded views show everything else: no shortening inside them */
:is(.tl-card-body, .tl-pcard-body, .tl-pop) :is(.tl-stat-value, .tl-update-text, .tl-attr-value:not(.tl-blocker)) {
  white-space: normal;
  overflow: visible;
  text-overflow: clip;
}
.tl-stats { grid-template-columns: repeat(auto-fill, minmax(min(150px, 100%), 1fr)); }
.tl-attr > * { min-width: 0; }
.tl-date { max-width: 100%; }
.tl-pop { max-width: calc(100vw - 16px); max-height: min(100vh - 16px, var(--tl-pop-room, 100vh)); overflow: auto; }
.tl-pop-states { min-width: 0; }

/* ---- Keyboard, touch and small screens ---------------------------------- */

/* whatever the keyboard is on shows a ring */
:is(.tl-board, .tl-projects, .tl-focus, .tl-pop, .tl-taskbar) :is(button, select, input, summary, a, [tabindex]):focus-visible {
  outline: 2px solid var(--tl-accent);
  outline-offset: 2px;
}
:is(.tl-card, .tl-pcard) > summary:focus-visible { border-radius: 8px; }
/* a Focus section cuts off what is outside its rows, so there the ring,
   and the outline of a failed change below, is drawn inside the row */
#sb-main .tl-focus .sb-nav-row:is(:focus-visible, [data-tl-failed]) { outline-offset: -2px; }
.tl-board .tl-unlisted:is(:focus-visible, [data-tl-failed]) { outline-offset: -2px; } /* the same at the board's edge */
/* a control whose write failed, until it is used again or the widget is
   drawn again; its tooltip says why */
:is(.tl-board, .tl-projects, .tl-focus, .tl-pop) [data-tl-failed] {
  outline: 2px solid var(--tl-red);
  outline-offset: 2px;
}

/* fingers need more room than a pointer */
@media (pointer: coarse) {
  :is(.tl-button, .tl-filter, .tl-pop-state, .tl-toggle-closed, .tl-newtask, .tl-unlisted, .tl-date) { min-height: 36px; }
  .tl-attr-clear { min-width: 32px; min-height: 32px; }
  #sb-main .tl-focus .sb-inline-view-body .sb-nav-row { min-height: 44px; }
  .tl-bl-toggle { min-height: 32px; }
}

/* a narrow list, on a phone or in the panel */
@container tl-focus (max-width: 600px) {
  /* a Focus row: the title wraps, and what is known about the task follows
     on one line under it; the ⋯ menu keeps the right edge */
  #sb-main .tl-focus .sb-inline-view-body .tl-task {
    display: grid;
    grid-template-columns: auto minmax(0, 1fr) auto;
    align-items: start;
    gap: 2px 10px;
    padding: 8px 4px 8px 12px !important;
    contain-intrinsic-height: auto 40px; /* a title and a line of chips */
  }
  .tl-focus .tl-task > .sb-nav-icon { align-self: start; margin-top: 0.22em; }
  #sb-main .tl-focus .sb-inline-view-body .tl-task > .sb-nav-primary { white-space: normal; }
  .tl-focus .tl-task > .sb-nav-trailing { grid-area: 2 / 2; max-width: none; overflow: visible; flex-wrap: wrap; gap: 2px 12px; }
  #sb-main .tl-focus .tl-task > .sb-row-actions { grid-area: 1 / 3 / 3 / 4; align-self: center; margin: 0; }
}

@media (max-width: 640px) {
  /* the board scrolls sideways one readable column at a time */
  .tl-board { grid-auto-columns: minmax(min(78vw, 18em), 1fr); scroll-snap-type: x proximity; }
  .tl-col { scroll-snap-align: start; }

  /* the filters stay on one line and scroll */
  .tl-filterbar { flex-wrap: nowrap; overflow-x: auto; scrollbar-width: none; padding-bottom: 2px; }
  .tl-filterbar::-webkit-scrollbar { display: none; }
  .tl-filterbar :is(.tl-filter, .tl-reset):focus-visible { outline-offset: -2px; } /* the bar cuts off the rest */
  .tl-filter, .tl-reset { flex: none; }
  .tl-reset { margin-left: 0; }
  .tl-filterbar:not(:has(.tl-filter-on)) .tl-reset { display: none; }

  /* the task panel is a sheet at the bottom of the screen */
  .tl-pop {
    left: 8px !important;
    right: 8px;
    top: auto !important;
    bottom: 8px !important;
    width: auto;
    max-height: min(80vh, var(--tl-pop-room, 100vh));
    padding: 14px;
    border-radius: 12px;
  }
  .tl-pop-over { top: 8px !important; bottom: auto !important; }
}

@media (prefers-reduced-motion: reduce) {
  :is(.tl-board, .tl-projects, .tl-focus) * { transition: none !important; }
}
```

```space-lua
-- boot: true
-- Pages tagged #project get an icon and the class tl-project-page, which
-- the stylesheet uses to hide the Linked Tasks and Linked Mentions panels.
-- A boot block, so the first index on a fresh client already sees it. The
-- icon is only decoration: nothing in Throughline looks at it. A page's own
-- icon still wins.
config.define("throughline.projectIcon", {
  description = "Icon of project pages: a Lucide icon name, such as folder-kanban or rocket. A page's own icon wins.",
  type = "string",
  default = "folder-kanban",
  ui = { category = "Throughline", label = "Project icon", priority = 1 },
})

tag.define {
  name = "project",
  icon = config.get("throughline.projectIcon", "folder-kanban"),
  pageDecoration = { cssClasses = { "tl-project-page" } },
}
```
