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

  test("listedOn: every list but the updates", function()
    local function on(text) return fn.listedOn(fn.splitLines(text)) end
    eq(on("- [[Tasks/a]]\n\n## Tasks\n\n1. [[Tasks/b|B]]\n   - [[Tasks/c]]\n\nsee [[Tasks/d]]\n\n## Updates\n### 2026-12-25\n- [[Tasks/e]] is done\n\n## Later\n- [[Tasks/f]]\n"),
      { ["Tasks/a"] = true, ["Tasks/b"] = true, ["Tasks/c"] = true, ["Tasks/f"] = true })
    eq(on("# Updates\n- [[Tasks/a]]\n## Tasks\n- [[Tasks/b]]\n"), { ["Tasks/b"] = true })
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
end
