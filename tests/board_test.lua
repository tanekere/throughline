-- What the index calls a task but is none (D2), states that are not
-- configured (D4, E12), and task pages the project does not list (F1).
return function(t)
  local tl, fn, eq, test, fake = t.tl, t.fn, t.eq, t.test, t.fake

  local function task(page, pos, name, state, more)
    local o = { tag = "task", ref = page .. "@" .. pos, page = page, pos = pos, name = name, state = state }
    for k, v in pairs(more or {}) do o[k] = v end
    return o
  end
  -- objects tagged #task as SilverBullet 3.0.1 returns them
  local function others()
    return {
      { tag = "page", ref = "Notes/p", name = "Notes/p", tags = { "task" }, state = "DOING", parent = "x", time = "2h" },
      { tag = "page", ref = "Tasks/p", name = "Tasks/p", tags = { "task" } },
      { tag = "paragraph", ref = "Tasks/a@0", page = "Tasks/a", pos = 0, text = "about #task", tags = { "task" } },
      { tag = "item", ref = "Tasks/a@5", page = "Tasks/a", pos = 5, name = "i", parent = "Tasks/a@1", tags = { "task" } },
      { tag = "header", ref = "Notes/n@9", page = "Notes/n", pos = 9, name = "Head ", tags = { "task" } },
      { tag = "table", ref = "Notes/n@30", page = "Notes/n", pos = 30, tags = { "task" } },
    }
  end

  test("pages, paragraphs, items, headings and rows tagged task are no tasks", function()
    fake.tasks = others()
    table.insert(fake.tasks, task("Tasks/a", 40, "real", "DOING", { links = { "Projects/P" } }))
    table.insert(fake.tasks, task("Tasks/a", 60, "sub", " ", { parent = "Tasks/a@40" }))
    fake.pages["Projects/P"] = "---\ntags: project\n---\n"
    local data = fn.focusData()
    eq(data.index.total, 1)
    eq(data.byName["doing\tp:Tasks/a"].label, "real")
    eq(#tl.sources("Projects/P"), 1)
    eq(#fn.subtasksByPage()["Tasks/a"], 1)
    local d = fn.projectData("2026-12-25")[1]
    eq({ d.open, d.total, d.time.all }, { 1, 1, 0 })
  end)

  test("attributes that take the place of a task's own fields", function()
    local got = fn.cleanTasks({
      { tag = "task", ref = "Notes/n@4", range = { 4, 30 }, page = 5, pos = "q", name = 7, state = 3, links = "a", tags = "home" },
      { tag = "task", ref = "word", range = { 4, 30 }, page = 5, pos = 4, name = "lost", state = " " },
      { tag = "task", ref = "Notes/n@40", range = { 40, 50 }, page = "Notes/n", pos = 40 },
    })
    eq(#got, 2)
    eq({ got[1].page, got[1].pos, got[1].name, got[1].state, got[1].links, got[1].tags },
      { "Notes/n", 4, "7", "3", nil, { "home" } })
    eq({ got[2].name, got[2].state }, { "", " " })
  end)

  test("an unknown state goes to the first planned column", function()
    eq({ tl.columnOf("doing"), tl.columnOf("IN PROGRESS"), tl.columnOf("DOING") }, { "To do", "To do", "Doing" })
    eq({ tl.columnOf("X"), tl.columnOf("CANCELLED") }, { "closed", "closed" })
    eq({ fn.isUnknownState("doing"), fn.isUnknownState("DOING"), fn.isUnknownState("X") }, { true, false, false })
  end)

  test("a default state taken out of the settings is unknown too", function()
    fake.config["throughline.states"] = {
      { state = "NOW", label = "Now", category = "active" },
      { state = "IDEA", label = "Idea", category = "planned", column = "Next" },
      { state = " ", label = "Planned", category = "planned" },
      { state = "x", label = "Done", category = "done" },
    }
    eq({ tl.columnOf("DOING"), tl.columnOf("BACKLOG"), tl.columnOf("CANCELLED") }, { "Next", "Next", "closed" })
    fake.config["throughline.states"] = { { state = "NOW", label = "Now", category = "active" } }
    tl.stateCache = nil
    eq(tl.columnOf("doing"), "Now")
  end)

  test("the overview counts an unknown state in that column", function()
    fake.pages["Projects/P"] = "---\ntags: project\n---\n"
    local links = { links = { "Projects/P" } }
    fake.tasks = { task("Tasks/a", 0, "a", "doing", links), task("Tasks/b", 0, "b", " ", links), task("Tasks/c", 0, "c", "x", links) }
    local d = fn.projectData("2026-12-25")[1]
    eq(d.counts, { ["To do"] = 2, closed = 1 })
    eq(d.open, 2)
  end)

  test("the overview counts a task done by its attribute as Done, like the board", function()
    fake.pages["Projects/P"] = "---\ntags: project\n---\n"
    local function t(page, state, done) return task(page, 0, page, state, { links = { "Projects/P" }, done = done, due = "2026-12-01" }) end
    fake.tasks = { t("Tasks/a", " ", "2026-12-20"), t("Tasks/b", " "), t("Tasks/c", "CANCELLED", true), t("Tasks/d", " ", false) }
    local d = fn.projectData("2026-12-25")[1]
    eq(d.counts, { ["To do"] = 2, closed = 2 })
    eq({ d.open, d.done, d.total, d.progress, d.overdue }, { 2, 1, 3, 33, 2 })
  end)

  test("listedOn: every list but the updates, with the line of each task", function()
    local function on(text) return fn.listedOn(fn.splitLines(text)) end
    eq(on("- [[Tasks/a]]\n\n## Tasks\n\n1. [[Tasks/b|B]]\n   - [[Tasks/c]]\n\nsee [[Tasks/d]]\n\n## Updates\n### 2026-12-25\n- [[Tasks/e]] is done\n\n## Later\n- [[Tasks/f]]\n"),
      { ["Tasks/a"] = 1, ["Tasks/b"] = 5, ["Tasks/c"] = 6, ["Tasks/f"] = 15 })
    eq(on("# Updates\n- [[Tasks/a]]\n## Tasks\n- [[Tasks/b]]\n"), { ["Tasks/b"] = 4 })
  end)

  test("listedOn: an item with more text is a card's place only under Tasks", function()
    local function on(text) return fn.listedOn(fn.splitLines(text)) end
    local more = "- [[Tasks/a]] waits\n- [[Tasks/b|B [1] x]] [due: 2026-12-30] [[Projects/P]] [[Projects/Q|Q]]\n- [[Tasks/c]]\n  and more\n- [[Tasks/d]] [[People/Bob]]\n"
    eq(on("## Notes\n" .. more), { ["Tasks/b"] = 3 })
    eq(on("# Tasks\n## Group\n" .. more), { ["Tasks/a"] = 3, ["Tasks/b"] = 4, ["Tasks/c"] = 5, ["Tasks/d"] = 7 })
    -- one with only the link goes first, but not from another part, and what is
    -- under a note is the note's
    eq(on("## Tasks\n- [[Tasks/a]] waits\n- [[Tasks/a]]\n"), { ["Tasks/a"] = 3 })
    eq(on("## Tasks\n- [[Tasks/a]] waits\n## Later\n- [[Tasks/a]]\n- [[Tasks/b]] waits\n  - [[Tasks/c]]\n"), { ["Tasks/a"] = 2 })
    eq(on("- [[Tasks/a]]\n## Tasks\n- [[Tasks/a]]\n"), { ["Tasks/a"] = 3 })
    -- what does not make it more text
    eq(on("- [[Tasks/a]]\na paragraph\n- [[Tasks/b]]\n${x()}\n- [[Tasks/c]] $c-1 <!-- why -->\n- [[Tasks/d|D]].\n<!-- x -->\n- [[Tasks/e]] $5\n"),
      { ["Tasks/a"] = 1, ["Tasks/b"] = 3, ["Tasks/c"] = 5, ["Tasks/d"] = 6 })
  end)

  test("without a Tasks heading a list of updates is not the task list", function()
    local ls = { "text", "", "## Updates", "- [[Tasks/a]] is done", "" }
    fn.appendToList(ls, "- [[Tasks/b|B]]")
    eq(ls, { "text", "", "## Updates", "- [[Tasks/a]] is done", "", "## Tasks", "", "- [[Tasks/b|B]]" })
  end)

  -- a board element with one card per { page, title }, all not in the list
  local function button(cards)
    local list = { length = #cards }
    list.item = function(i)
      return { getAttribute = function(k) return cards[i + 1][k == "data-page" and 1 or 2] end }
    end
    return {
      getAttribute = function() end,
      closest = function() return { querySelectorAll = function() return list end } end,
    }
  end

  test("addToList adds what is missing, in the board's order, and Undo takes it out", function()
    local before = "## Tasks\n\n- [[Tasks/a|A]]\n\n## Updates\n- [[Tasks/c]] started\n"
    fake.pages["Projects/P"] = before
    tl.addToList("Projects/P", button({ { "Tasks/c", "C" }, { "Tasks/a", "A" }, { "Tasks/b", "" } }))
    eq(fake.pages["Projects/P"], "## Tasks\n\n- [[Tasks/a|A]]\n- [[Tasks/c|C]]\n- [[Tasks/b|b]]\n\n## Updates\n- [[Tasks/c]] started\n")
    eq(fake.notes[1].msg, "2 tasks added to the list")
    tl.undoLast()
    eq(fake.pages["Projects/P"], before)
    eq(fake.notes[2].msg, "Undone: 2 tasks added to the list")
  end)

  test("addToList: one task by name, none twice, a page edited since is kept", function()
    fake.pages["Projects/P"] = "## Tasks\n"
    tl.addToList("Projects/P", button({ { "Tasks/b", "Buy milk" } }))
    eq(fake.notes[1].msg, "\"Buy milk\" added to the list")
    local now = fake.pages["Projects/P"]
    tl.addToList("Projects/P", button({ { "Tasks/b", "Buy milk" } }))
    eq(fake.pages["Projects/P"], now)
    eq(fake.notes[2].msg, "Already in the list")
    fake.pages["Projects/P"] = now .. "more\n"
    tl.undoLast()
    eq(fake.pages["Projects/P"], now .. "more\n")
    eq(fake.notes[3], { msg = "Could not undo the list on Projects/P: the page has changed since", kind = "error" })
  end)

  test("addToList says why it could not write", function()
    local el = button({ { "Tasks/b", "B" } })
    el.setAttribute = function() end
    tl.addToList("Projects/none", el)
    eq(fake.notes[1].kind, "error")
    eq(fake.pages["Projects/none"], nil)
  end)

  -- what `draw` makes: { class = , text = } of every element with a class
  local function drawn(draw)
    local real, out = dom, {}
    dom = setmetatable({ text = function(s) return { text = tostring(s) } end }, { __index = function(_, tag)
      return function(o)
        local text = ""
        for _, c in ipairs(o) do text = text .. (type(c) == "table" and rawget(c, "text") or type(c) == "string" and c or "") end
        out[#out + 1] = { class = o.class or "", text = text, open = o.open, page = o["data-page"] }
        return setmetatable({ text = text, length = 0 }, getmetatable(real.div))
      end
    end })
    local ok, err = pcall(draw)
    dom = real
    if not ok then error(err, 0) end
    return function(class)
      local got = {}
      for _, e in ipairs(out) do if string.find(" " .. e.class .. " ", " " .. class .. " ", 1, true) then got[#got + 1] = e end end
      return got
    end
  end
  local PROJECT = "---\ntags: project\n---\n"

  test("cards the page does not list: by due date, then by page; an update gives no place", function()
    fake.pages["Projects/P"] = PROJECT .. "## Tasks\n- [[Tasks/d]]\n\n## Updates\n- [[Tasks/c]] is done\n"
    local links = { links = { "Projects/P" } }
    for _, n in ipairs({ "c", "b", "d", "a" }) do table.insert(fake.tasks, task("Tasks/" .. n, 0, n, " ", links)) end
    table.insert(fake.tasks, task("Tasks/z", 0, "z", " ", { links = { "Projects/P" }, due = "2027-01-01" }))
    local pages = {}
    for _, e in ipairs(drawn(function() tl.board("Projects/P") end)("tl-card")) do table.insert(pages, e.page) end
    eq(pages, { "Tasks/d", "Tasks/z", "Tasks/a", "Tasks/b", "Tasks/c" })
  end)

  test("a card opened on one board is not open on another (E25)", function()
    fake.pages["Projects/P"], fake.pages["Projects/Q"] = PROJECT, PROJECT
    fake.tasks = { task("Tasks/a", 0, "a", " ", { links = { "Projects/P", "Projects/Q" } }) }
    tl.openUI["card:Projects/P:Tasks/a"] = true
    local function open(project) return drawn(function() tl.board(project) end)("tl-card")[1].open end
    eq({ open("Projects/P"), open("Projects/Q") }, { "open", nil })
    tl.openUI = {}
  end)

  test("a blank state that is not configured shows as [ ]", function()
    fake.config["throughline.states"] = { { state = "NOW", category = "active" } }
    fake.pages["Projects/P"] = PROJECT
    fake.tasks = { task("Tasks/a", 0, "a", " ", { links = { "Projects/P" } }) }
    local seen = drawn(function() tl.board("Projects/P") end)
    eq(seen("tl-unknown")[1].text, "[ ]")
  end)

  test("unlistedCards leaves out those being deleted", function()
    tl.deleting["Tasks/a"] = true
    local got = tl.unlistedCards(button({ { "Tasks/a", "A" }, { "Tasks/b", "B" } }).closest())
    eq({ #got, got[1].getAttribute("data-page") }, { 1, "Tasks/b" })
  end)

  test("titleOf: from the page while the index does not have it (E25)", function()
    fake.pages["Tasks/new"] = "---\nx: 1\n---\n1. [DOING] Write it\nall [due: 2027-01-01] [[Projects/P]]\n  - [ ] sub\n"
    fake.pages["Notes/n"] = "- [ ] a note's task\n"
    fake.pages["Tasks/none"] = "text\n"
    eq({ tl.titleOf("Tasks/new"), tl.titleOf("Tasks/none"), tl.titleOf("Tasks/gone"), tl.titleOf("Notes/n") },
      { "Write it all", "none", "gone", "n" })
  end)

  test("the overview: only cancelled tasks, days to come, and times that cannot be read (E18, E25)", function()
    fake.current = "index"
    fake.pages["Projects/P"] = PROJECT
    local function entry(page, time) return { links = { "Projects/P" }, time = time } end
    fake.tasks = { task("Tasks/a", 0, "a", "CANCELLED", { links = { "Projects/P" } }) }
    for i, e in ipairs({ { "Journal/2026-12-25", "1h30" }, { "Journal/2026-12-26", "10h" }, { "Journal/2026-12-01", "1h" },
                         { "Notes/n", "2h" }, { "Journal/2026-12-24", "1:30" } }) do
      table.insert(fake.tasks, task(e[1], i, "t", " ", { links = { "Projects/P" }, time = e[2] }))
    end
    local d = fn.projectData("2026-12-25")[1]
    eq(d.time, { week = 90, month = 150, all = 870 })
    eq(d.oddTimes, { "[time: 1:30] on Journal/2026-12-24" })
    eq({ d.total, d.progress, #d.tasks }, { 0, nil, 1 })
    tl.openUI["pcard:Projects/P"] = true
    local seen = drawn(function() tl.projects() end)
    eq(seen("tl-progress-none")[1].text, "All cancelled")
    eq(seen("tl-bad")[1].text, "Time not counted[time: 1:30] on Journal/2026-12-24")
    fake.tasks = {}
    seen = drawn(function() tl.projects() end)
    eq(seen("tl-progress-none")[1].text, "No tasks")
    eq(#seen("tl-bad"), 0)
    tl.openUI = {}
  end)

  test("an overview limited to finished projects shows them (E21)", function()
    fake.pages["Projects/P"] = PROJECT
    fake.current = "index"
    local function shows(opts)
      local seen = drawn(function() tl.projects(opts) end)
      return { #seen("tl-show-closed"), #seen("tl-toggle-closed") }
    end
    eq({ shows(), shows({ status = "active" }), shows({ status = "misspelt" }) }, { { 0, 1 }, { 0, 1 }, { 0, 1 } })
    eq({ shows({ status = "done" }), shows({ status = { "Done", "dropped" }, showCompleted = false }) }, { { 1, 0 }, { 1, 0 } })
    eq({ shows({ status = { "active", "done" } }), shows({ status = { "active", "done" }, showCompleted = false }) }, { { 1, 1 }, { 0, 1 } })
    fake.store["throughline.showClosed:index"] = "0"
    eq({ shows({ status = "done" }), shows({ status = { "active", "done" } }) }, { { 1, 0 }, { 0, 1 } })
  end)
end
