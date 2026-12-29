-- Values of a type or form Throughline does not expect, in attributes,
-- settings and widget options (E8, E16, E17, E19, E22, E24): each may cost its
-- own chip, never a view.
return function(t)
  local tl, fn, eq, test, fake = t.tl, t.fn, t.eq, t.test, t.fake

  local function task(page, name, more)
    local o = { tag = "task", ref = page .. "@0", page = page, pos = 0, name = name, state = " ", links = { "Projects/P" } }
    for k, v in pairs(more or {}) do o[k] = v end
    return o
  end

  test("dateOf: an ISO date, with a time or in quotes for the index, or nil", function()
    eq({ tl.dateOf("2026-12-31"), tl.dateOf("2026-12-25 14:00"), tl.dateOf("2026-12-20T09:00:00.000Z"), tl.dateOf("2024-02-29") },
      { "2026-12-31", "2026-12-25", "2026-12-20", "2024-02-29" })
    eq({ tl.dateOf("2026-1-5"), tl.dateOf("2026-1-15 9:00"), tl.dateOf("2026-11-5") }, { "2026-01-05", "2026-01-15", "2026-11-05" })
    for _, v in ipairs({ 5, 2027, true, false, "", "next week", "2026-13-45", "2026-02-30", "2026-12-255", "2026-2-30", "2026-0-5", "2026-1-", "1/2/2026", "\"2026-12-31\"" }) do
      eq(tl.dateOf(v), nil, tostring(v))
    end
    eq(tl.dateOf(nil), nil)
    eq({ fn.shortDate("2026-12-31"), fn.shortDate("2026-13-45"), fn.shortDate("soon") }, { "Dec 31", "2026-13-45", "soon" })
  end)

  test("percentOf: numbers, also with a %, within 0 to 100", function()
    eq({ tl.percentOf(60), tl.percentOf("60%"), tl.percentOf(" 40 % "), tl.percentOf("33.4"), tl.percentOf(150), tl.percentOf(-5) },
      { 60, 60, 40, 33, 100, 0 })
    for _, v in ipairs({ true, "", "half", "1/2", "%" }) do eq(tl.percentOf(v), nil, tostring(v)) end
    eq(tl.percentOf(nil), nil)
  end)

  test("cleanAttrs keeps what was written another way", function()
    local got = tl.cleanAttrs({ due = "2026-12-25 14:00", scheduled = 5, progress = "60%", written = "x" })
    eq(got, { due = "2026-12-25", progress = 60, written = { due = "2026-12-25 14:00", scheduled = "5", progress = "60%" } })
    eq(tl.cleanAttrs({ due = "2026-12-25", scheduled = "", progress = 60, written = "x" }), { due = "2026-12-25", progress = 60 })
    eq(tl.cleanAttrs({ due = false }), { written = { due = "false" } })
  end)

  test("a day that does not exist shows as written, though the index rolls it over", function()
    local text = "a [due: 2026-13-45] [scheduled: '2026-02-30']"
    -- a date another task has for real is no reason to believe this one
    tl.cleanAttrs({ due = "2027-02-14", text = "b [due: 2027-02-14]" })
    local got = tl.cleanAttrs({ due = "2027-02-14", scheduled = "2026-02-30", text = text })
    eq({ got.due, got.scheduled, got.written }, { nil, nil, { due = "2026-13-45", scheduled = "2026-02-30" } })
    eq(tl.cleanAttrs({ due = "2027-02-14", text = "b [due:2027-02-14]" }).due, "2027-02-14")
    eq(tl.cleanAttrs({ due = "2027-02-14", text = "from elsewhere" }).due, "2027-02-14")
  end)

  test("a chip for a date: with its time in the tooltip, or as written", function()
    local chips = fn.dateChips(tl.cleanAttrs({ state = " ", due = "2026-12-25 14:00", scheduled = "next week" }), "2026-12-25")
    eq({ chips[1].text, chips[1].title, chips[1].cssClass }, { "Today", "due 2026-12-25 14:00", "tl-chip tl-d-due tl-today" })
    eq({ chips[2].text, chips[2].cssClass }, { "next week", "tl-chip tl-odd tl-d-scheduled" })
    -- 1 sorts before every date, and is not overdue
    eq(fn.dateChips(tl.cleanAttrs({ state = " ", due = 1 }), "2026-12-25")[1].cssClass, "tl-chip tl-odd tl-d-due")
  end)

  test("2026-1-5 is a day in the chip, the form, a link and an update, and stays as written", function()
    fake.pages["Tasks/a"] = "- [ ] a [due: 2026-1-5]\n"
    local chip = fn.dateChips(tl.cleanAttrs({ state = " ", due = "2026-1-5" }), "2026-01-04")[1]
    eq({ chip.text, chip.title, chip.cssClass }, { "Jan 5", "due 2026-1-5", "tl-chip tl-d-due" })
    eq(fn.dateChips(tl.cleanAttrs({ state = " ", due = "2026-1-5" }), "2026-01-10")[1].cssClass, "tl-chip tl-d-due tl-overdue")
    eq({ tl.dateOf(tl.taskAttrs("Tasks/a").due), select(2, tl.stateAndDue(fake.pages["Tasks/a"])) }, { "2026-01-05", "2026-01-05" })
    eq(tl.updatesOf("### 2026-1-5 [health: at-risk]\nx\n")[1].date, "2026-01-05")
    tl.setTaskPageState("Tasks/a", "DOING")
    eq(fake.pages["Tasks/a"], "- [DOING] a [due: 2026-1-5]\n")
  end)

  test("the form has a list given as a date whole, and a link's target", function()
    fake.pages["Tasks/a"] = "- [ ] a [due: [[1], [2, [3]]]] [blockedBy: [[Tasks/b|B]]] [scheduled: [[2026-12-31]]]\n"
    eq(tl.taskAttrs("Tasks/a"), { due = "[[1], [2, [3]]]", blockedBy = "Tasks/b", scheduled = "2026-12-31" })
  end)

  test("minutesOf: nil for a time that is not finite or cannot be read", function()
    for _, v in ipairs({ "1e400", 1 / 0, string.rep("9", 400) .. "h", "soon", true }) do eq(fn.minutesOf(v), nil) end
    eq({ fn.minutesOf("2h30m"), fn.minutesOf(1.5) }, { 150, 90 })
  end)

  local function oddTasks()
    fake.pages["Projects/P"] = "---\ntags: project\n---\n"
    fake.tasks = {}
    for i, v in ipairs({ 5, true, false, "", "next week", "2026-13-45", "2020-01-01", "2020-01-01 10:00" }) do
      table.insert(fake.tasks, task("Tasks/d" .. i, "d" .. i, { due = v, scheduled = v, progress = v, blockedBy = v, time = v, date = v }))
    end
    table.insert(fake.tasks, task("Tasks/x", "x", { tags = { 1, "a", true } }))
  end

  test("a board, the overview and Focus are drawn with every odd value", function()
    oddTasks()
    tl.board("Projects/P")
    local d = fn.projectData("2026-12-25")[1]
    eq({ d.open, d.overdue, d.nextDue }, { 9, 2, "2020-01-01" })
    oddTasks() -- the real index gives new objects each time
    local data = fn.focusData()
    eq(data.index.total, 9)
    eq(data.index.sections, { overdue = 2, later = 7 })
    eq(data.used.tags, { ["1"] = true, a = true, ["true"] = true })
  end)

  test("a time entry with links or a date that are none counts by its page's day", function()
    fake.pages["Projects/P"] = "---\ntags: project\n---\n"
    fake.tasks = {
      task("Journal/2026-12-24", "a", { time = 2, date = 5 }),
      task("Journal/2026-12-24", "b", { ref = "Journal/2026-12-24@9", pos = 9, time = "1h", links = "a" }),
    }
    eq(fn.projectData("2026-12-25")[1].time, { week = 120, month = 120, all = 120 })
  end)

  test("a dated subtask stays in Focus when its date cannot be read", function()
    fake.tasks = {
      task("Tasks/a", "own"),
      task("Tasks/a", "sub", { ref = "Tasks/a@9", pos = 9, parent = "Tasks/a@0", due = "soon" }),
      task("Tasks/a", "plain", { ref = "Tasks/a@19", pos = 19, parent = "Tasks/a@0" }),
    }
    eq(fn.focusData().index.total, 2)
  end)

  test("the due date of a link: the day, or what is written", function()
    eq({ tl.stateAndDue("- [ ] a [due: \"2026-12-31\"]\n") }, { " ", "2026-12-31" })
    eq({ tl.stateAndDue("- [ ] a [due: 2026-12-31 9:00]\n") }, { " ", "2026-12-31" })
    eq({ tl.stateAndDue("- [ ] a [due: next week]\n") }, { " ", "next week" })
    eq({ tl.stateAndDue("- [ ] a [due: ]\n") }, { " ", false })
    fake.tasks = { task("Tasks/a", "a", { due = "2026-12-31 9:00" }), task("Tasks/b", "b", { due = 5 }), task("Tasks/c", "c") }
    eq({ tl.dueOf("Tasks/a"), tl.dueOf("Tasks/b"), tl.dueOf("Tasks/c") }, { "2026-12-31", "5", false })
  end)

  test("a change leaves the odd values of the others as written", function()
    fake.pages["Tasks/a"] = "- [ ] a [due: \"2026-12-31\"] [progress: 60%] [scheduled: soon]\n"
    tl.setTaskAttr("Tasks/a", "blockedBy", "[[Tasks/b]]")
    tl.setTaskPageState("Tasks/a", "DOING")
    eq(fake.pages["Tasks/a"], "- [DOING] a [due: \"2026-12-31\"] [progress: 60%] [scheduled: soon] [blockedBy: [[Tasks/b]]]\n")
  end)

  test("states without a label, of another type, or in an unknown category", function()
    fake.config["throughline.states"] = {
      { state = " " }, { state = "REVIEW", category = "active" }, { state = 5, label = true, column = 7 }, "NOW",
      { state = "DOING", category = "actve", label = "" }, { label = "none" }, { state = "x", category = "done" },
    }
    local labels = {}
    for _, st in ipairs(tl.states()) do table.insert(labels, st.label) end
    eq(labels, { "Planned", "REVIEW", "true", "NOW", "DOING", "x" })
    eq({ tl.columnOf("REVIEW"), tl.columnOf("5"), tl.categoryOf("DOING"), tl.labelOf("REVIEW") }, { "REVIEW", "7", "actve", "REVIEW" })
    tl.states()
    eq(fake.notes, {
      { msg = "throughline.states: \"actve\", the category of DOING, is not one of backlog, planned, active, held, done, cancelled", kind = "error" },
      { msg = "throughline.states: entry 6 has no state", kind = "error" },
    })
    oddTasks()
    tl.board("Projects/P")
  end)

  test("a list changed in place shows, and what is wrong with it is said once (B1)", function()
    local list = { { state = " ", label = "Planned", category = "planned" }, { state = "x", label = "Done", category = "done" } }
    fake.config["throughline.states"] = list
    local function now()
      tl.stateCache = nil -- the tick does this once a second
      local out = {}
      for _, st in ipairs(tl.states()) do table.insert(out, st.state .. "=" .. tl.columnOf(st.state)) end
      return table.concat(out, ",")
    end
    eq(now(), " =Planned,x=closed")
    table.insert(list, { state = "REVIEW", label = "Review", category = "active" })
    eq(now(), " =Planned,x=closed,REVIEW=Review")
    list[3].label, list[3].column, list[3].icon = "R", "Doing", "eye"
    eq({ now(), tl.labelOf("REVIEW"), tl.states()[3].icon }, { " =Planned,x=closed,REVIEW=Doing", "R", "eye" })
    list[3].category = "done"
    eq(now(), " =Planned,x=closed,REVIEW=closed")
    list[1], list[3] = list[3], list[1]
    eq(now(), "REVIEW=closed,x=closed, =Planned")
    list[1] = { state = "NOW" }
    table.remove(list, 2)
    eq(now(), "NOW=NOW, =Planned")
    table.insert(list, { label = "none" })
    now(); now()
    eq(#fake.notes, 1)

    local statuses = { { status = "a", category = "started" } }
    fake.config["throughline.projectStatuses"] = statuses
    eq(#tl.projectStatuses(), 1)
    table.insert(statuses, { status = "b" })
    eq(tl.statusOf({ status = "b" }).unknown, nil)
  end)

  test("a status or state without a usable category is not the default (B2)", function()
    for _, cat in ipairs({ "none", "actve" }) do
      local first = { status = "idea", label = "Idea" }
      if cat ~= "none" then first.category = cat end
      fake.config["throughline.projectStatuses"] = { first, { status = "active", category = "started" } }
      eq({ tl.statusOf({}).status, tl.statusOf({ status = "idea" }).category == "started" }, { "active", false })
      -- nor is an update expected of it
      eq(tl.healthOf(tl.statusOf({ status = "idea" }), { { date = "2026-01-01", health = "on-track" } }, "2026-12-25").key, "on-track")
    end
    fake.config["throughline.states"] = { { state = "REVIEW", category = "actve" }, { state = "TODO", category = "planned" }, { state = "x", category = "done" } }
    tl.stateCache = nil
    eq(string.match(fake.pages[tl.newTask("Call")], "%- .*"), "- [TODO] Call\n")
  end)

  test("settings of another type (S1)", function()
    local function days(v)
      fake.config["throughline.updateDays"], fake.config["throughline.upcomingDays"] = v, v
      return { tl.updateDays(), tl.upcomingDays() }
    end
    eq({ days("14"), days("soon"), days(true), days({}), days(""), days(0 / 0) }, { { 14, 14 }, { 7, 7 }, { 7, 7 }, { 7, 7 }, { 7, 7 }, { 7, 7 } })
    eq({ days(3.5), days(-1), days(1 / 0) }, { { 3.5, 3 }, { 0, 0 }, { 36500, 36500 } })
    oddTasks()
    fn.focusData()
    fn.projectData("2026-12-25")
    fake.config["throughline.states"], fake.config["throughline.projectStatuses"] = "abc", true
    eq({ #tl.states(), tl.states()[1].state, #tl.projectStatuses(), tl.statusOf({}).status }, { 1, " ", 1, "active" })
    eq(fake.notes, {
      { msg = "throughline.states: \"abc\" is not a list", kind = "error" },
      { msg = "throughline.projectStatuses: \"true\" is not a list", kind = "error" },
    })
    fake.config["throughline.states"] = { { state = "A", closed = "false", drop = "false" }, { state = "B", closed = true } }
    tl.stateCache = nil
    eq({ tl.categoryOf("A"), tl.categoryOf("B"), tl.states()[1].drop }, { "planned", "done" })
    fake.config["throughline.taskFolder"], fake.config["throughline.projectFolder"] = true, {}
    eq({ tl.taskFolder(), tl.projectFolder() }, { "Tasks/", "Projects/" })
  end)

  test("with no open state in the settings there is still a column for tasks", function()
    fake.config["throughline.states"] = {}
    eq(tl.columnOf("DOING"), "To do")
    fake.config["throughline.states"] = { { state = "x", category = "done" } }
    tl.stateCache = nil
    eq({ tl.columnOf(" "), tl.columnOf("x") }, { "To do", "closed" })
  end)

  test("project statuses and a page's status of any type", function()
    eq(tl.statusOf({ status = 5 }), { status = "5", label = "5", category = "started", unknown = true })
    eq({ tl.statusOf({ status = false }).status, tl.statusOf({ status = "" }).status, tl.statusOf({ status = " Done " }).status },
      { "active", "active", "done" })
    fake.config["throughline.projectStatuses"] = { { status = 5 }, { status = "late", category = "none" }, {} }
    eq({ tl.statusOf({ status = 5 }).label, tl.statusOf({ status = "LATE" }).category }, { "5", "none" })
    eq(#fake.notes, 2)
    fake.config["throughline.projectStatuses"] = {}
    eq(tl.statusOf({}).status, "active")
  end)

  test("updatesOf: other attributes round the health, quotes, days that do not exist", function()
    local ups = tl.updatesOf("### 2026-12-20 [by: Ann] [health: at-risk]\nAnn's\n\n### 2026-12-21 [health: \"On track\"] [by: B]\nB's\n"
      .. "### 2026-13-45 [health: at-risk]\nno day\n### 2026-12-22 [health: ]\nno health\n### 2026-12-19 [health: true]\nodd\n")
    local got = {}
    for _, u in ipairs(ups) do table.insert(got, u.date .. " " .. u.health .. " " .. u.text) end
    eq(got, { "2026-12-21 on-track B's", "2026-12-20 at-risk Ann's", "2026-12-19 true odd" })
  end)

  test("indexedUpdates: headings whose name or health is of another type", function()
    fake.headers = {
      { page = "Projects/A", name = 5, health = "on-track", pos = 1 },
      { page = "Projects/A", name = "2026-13-45", health = "on-track", pos = 2 },
      { page = "Projects/A", name = "2026-12-20", health = true, pos = 3 },
    }
    eq(fn.indexedUpdates({ ["Projects/A"] = true })["Projects/A"], { { date = "2026-12-20", health = "true", pos = 3 } })
  end)

  -- the options of each filter in the bar, "value (label)", by filter
  local function filters(filter, defaults)
    local real = dom
    dom = setmetatable({ text = function(s) return s end }, { __index = function(_, tag)
      return function(o) o.tag = tag; return o end
    end })
    local ok, bar = pcall(fn.focusFilters, { filter = filter, defaults = defaults }, { projects = {}, tags = {}, folders = {} })
    dom = real
    if not ok then error(bar, 0) end
    local out = {}
    local function walk(key, o)
      for _, c in ipairs(o) do
        if type(c) == "table" and c.tag == "option" then
          if c.value ~= "" then table.insert(out[key], c.value .. " (" .. c[1] .. ")" .. (c.selected and "*" or "")) end
        elseif type(c) == "table" then walk(key, c) end
      end
    end
    for _, s in ipairs(bar) do
      if s.tag == "select" then out[s["data-key"]] = {}; walk(s["data-key"], s) end
    end
    return out
  end
  local function has(list, what)
    local n = 0
    for _, x in ipairs(list) do if x == what then n = n + 1 end end
    return n
  end

  test("a filter Focus does not know stays set, once, and says so (E17)", function()
    local f = { state = "s:REVIEW", when = "tomorrow" }
    local got = filters(f, f)
    eq({ has(got.state, "s:REVIEW (REVIEW (unknown))*"), has(got.when, "tomorrow (tomorrow (unknown))*") }, { 1, 1 })
    got = filters({ state = "c:done" }, {})
    eq(has(got.state, "c:done (Done)*"), 1)
    -- set to something else, the starting filter is still there to go back to
    got = filters({ state = "s:DOING", when = "week" }, { state = "s:x", when = "someday" })
    eq({ has(got.state, "s:DOING (Doing)*"), has(got.state, "s:x (Done)"), has(got.when, "week (Next 7 days)*"), has(got.when, "someday (someday (unknown))") },
      { 1, 1, 1, 1 })
    got = filters({ state = "s: " }, {})
    eq({ #got.state, has(got.state, "s:  (Planned)*") }, { 9, 1 })
  end)

  test("option: text for any value, nil for none", function()
    eq({ tl.option(5), tl.option(true), tl.option(" ") }, { "5", "true", " " })
    eq(tl.option(false) == nil and tl.option("") == nil and tl.option(nil) == nil, true)
  end)

  test("a mistake in the settings is said again when it is made again, not when it moves", function()
    local list = { { state = " " }, { label = "none" }, { state = "A", category = "actve" } }
    fake.config["throughline.states"] = list
    local function said() local n = #fake.notes; tl.states(); tl.states(); return #fake.notes - n end
    eq(said(), 2)
    table.insert(list, 1, { state = "B" })
    eq(said(), 0)
    local bad = table.remove(list, 3)
    list[3].category = "active"
    eq(said(), 0)
    table.insert(list, bad)
    list[3].category = "actve"
    eq(said(), 2)
    table.insert(list, { label = "none too" })
    eq(said(), 1)
    eq(fake.notes[#fake.notes].msg, "throughline.states: entry 5 has no state")
    fake.config["throughline.states"] = 5
    eq(said(), 1)
    fake.config["throughline.states"] = list
    eq(said(), 3)
  end)
end
