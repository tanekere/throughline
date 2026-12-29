-- Follow-ups from the owner's answers (T9): the state cache's 60 s
-- fallback (#62), New task's picker order (#64), the 30 s Undo (#65) and
-- the interrupted delete (#66).
return function(t)
  local tl, fake, eq, test = t.tl, t.fake, t.eq, t.test

  -- js.window.performance.now(), set by hand
  local now = 0
  local real = js.window.performance.now
  local function at(seconds) now = seconds * 1000 end
  local function fakeClock() js.window.performance.now = function() return now end end
  local function realClock() js.window.performance.now = real end

  test("the state cache is dropped on its next read once 60 s old", function()
    fakeClock()
    at(1000)
    fake.tasks = { { page = "Tasks/a", pos = 0, state = " ", name = "a", links = {} } }
    eq(tl.stateOf("Tasks/a"), " ")
    fake.tasks = { { page = "Tasks/a", pos = 0, state = "x", name = "a", links = {} } }
    at(1059)
    eq(tl.stateOf("Tasks/a"), " ", "still cached at 59 s")
    at(1061)
    eq(tl.stateOf("Tasks/a"), "x", "rebuilt after 60 s")
    eq(tl.titleOf("Tasks/a"), "a")
    realClock()
  end)

  test("New task lists the open project first, then No project, then the rest", function()
    fake.pages["Projects/Website"] = "---\ntags: project\n---\n"
    fake.pages["Projects/Garden"] = "---\ntags: project\n---\n"
    fake.pages["Projects/Attic"] = "---\ntags: project\n---\n"
    fake.current = "Projects/Garden"
    fake.prompt = "buy seeds"
    tl.newTask()
    local names = {}
    for _, r in ipairs(fake.picked) do names[#names + 1] = r.name end
    eq(names, { "Projects/Garden", "No project", "Projects/Attic", "Projects/Website" })
  end)

  -- the delete fixture: a task page listed on a project page
  local P = "x\n\n- [[Tasks/c|c]]\n"
  local function setup()
    fake.pages["Tasks/c"] = "- [ ] the task\n"
    fake.pages["Projects/P"] = P
  end
  local function noteTexts()
    local out = {}
    for _, n in ipairs(fake.notes) do out[#out + 1] = n.msg end
    return out
  end

  test("Throughline: Undo undoes the last delete within 30 s, once", function()
    fakeClock()
    at(100)
    setup()
    tl.deleteTaskPage("Tasks/c")
    eq(fake.pages["Projects/P"], "x\n\n")
    eq(fake.timers[#fake.timers].ms, 30000, "the page goes after 30 s")
    at(129)
    tl.undoLast()
    eq(fake.pages["Projects/P"], P)
    eq(tl.deleting["Tasks/c"], nil)
    eq(fake.store["throughline.pendingDeletes"], {})
    tl.undoLast()
    eq(noteTexts(), { '"the task" deleted', '"the task" restored', "Nothing to undo" })
    -- the timer finds nothing left to delete
    fake.timers[#fake.timers].fn()
    eq(fake.deleted, {})
    realClock()
  end)

  test("after 30 s Throughline: Undo does nothing", function()
    fakeClock()
    at(100)
    setup()
    tl.deleteTaskPage("Tasks/c")
    at(131)
    tl.undoLast()
    eq(fake.pages["Projects/P"], "x\n\n")
    eq(fake.notes[#fake.notes].msg, "Nothing to undo")
    realClock()
  end)

  test("a pending delete is remembered until the page goes", function()
    setup()
    tl.deleteTaskPage("Tasks/c")
    eq(fake.store["throughline.pendingDeletes"], { ["Tasks/c"] = {
      at = fake.time, title = "the task", text = "- [ ] the task\n",
      pages = { { page = "Projects/P", before = P, after = "x\n\n" } },
    } })
    fake.timers[#fake.timers].fn()
    eq(fake.deleted, { "Tasks/c" })
    eq(fake.store["throughline.pendingDeletes"], {})
  end)

  test("an interrupted delete is resumed on the next load, with Undo", function()
    setup()
    tl.deleteTaskPage("Tasks/c")
    -- the tab closes: the in-memory state is lost, clientStore is not
    tl.deleting, tl.lastUndo, fake.timers, fake.notes = {}, nil, {}, {}
    -- too young: it may still belong to another tab, so it is looked at later
    fake.time = fake.time + 10
    tl.resumeDeletes()
    eq(tl.deleting["Tasks/c"], nil)
    eq(fake.timers[1].ms, 25000)
    fake.time = fake.time + 25
    fake.timers[1].fn()
    eq(tl.deleting["Tasks/c"], true)
    eq(noteTexts(), { 'Finishing the delete of "the task"' })
    eq(fake.store["throughline.pendingDeletes"]["Tasks/c"].at, fake.time, "claimed")
    tl.undoLast()
    eq(fake.pages["Projects/P"], P)
    eq(fake.pages["Tasks/c"], "- [ ] the task\n")
    eq(fake.store["throughline.pendingDeletes"], {})
  end)

  test("a resumed delete finishes after its 30 s; a missing page is just forgotten", function()
    setup()
    tl.deleteTaskPage("Tasks/c")
    tl.deleting, fake.timers = {}, {}
    fake.time = fake.time + 3600
    tl.resumeDeletes()
    eq(fake.timers[1].ms, 30000)
    fake.timers[1].fn()
    eq(fake.deleted, { "Tasks/c" })
    eq(fake.pages["Projects/P"], "x\n\n")
    fake.store["throughline.pendingDeletes"] = { ["Tasks/gone"] = { at = 0, title = "gone", pages = {} } }
    tl.resumeDeletes()
    eq(fake.store["throughline.pendingDeletes"], {})
  end)

  test("keeping subtasks as tasks: the confirmation says it cannot be undone", function()
    fake.pages["Tasks/c"] = "- [ ] the task\n  - [ ] one\n"
    fake.pick = "Delete it, and make its 1 subtask(s) tasks of their own"
    tl.deleteTaskPage("Tasks/c")
    eq(string.find(fake.confirmed, "\n\nThis cannot be undone.", 1, true) ~= nil, true, fake.confirmed)
    eq(fake.pages["Tasks/c"], nil)
    fake.reset()
    fake.pages["Tasks/c"] = "- [ ] the task\n  - [ ] one\n"
    fake.pick = "Delete it and its 1 subtask(s)"
    tl.deleteTaskPage("Tasks/c")
    eq(string.find(fake.confirmed, "cannot be undone", 1, true), nil, "that one has Undo")
  end)

  -- an interrupted delete, found again an hour later
  local function interrupted()
    setup()
    tl.deleteTaskPage("Tasks/c")
    tl.deleting, tl.lastUndo, fake.timers, fake.notes = {}, nil, {}, {}
    fake.time = fake.time + 3600
  end

  test("an unchanged page with no projection is resumed", function()
    interrupted()
    tl.resumeDeletes()
    eq(tl.deleting["Tasks/c"], true)
    eq(noteTexts(), { 'Finishing the delete of "the task"' })
    eq(fake.store["throughline.pendingDeletes"]["Tasks/c"].text, "- [ ] the task\n")
    eq(fake.syncs, 1, "synced before comparing")
  end)

  test("a projection put back on the page it was taken from keeps the page", function()
    interrupted()
    -- not in the index yet: found by reading Projects/P itself
    local query0 = query
    query = function(q) if string.find(q, "mention", 1, true) then return {} end return query0(q) end
    fake.pages["Projects/P"] = P
    tl.resumeDeletes()
    query = query0
    eq(tl.deleting["Tasks/c"], nil)
    eq(fake.store["throughline.pendingDeletes"], {})
    eq(fake.pages["Tasks/c"], "- [ ] the task\n")
  end)

  test("a page edited since its delete is kept, and the delete forgotten", function()
    interrupted()
    fake.pages["Tasks/c"] = "- [ ] the task\nnew note\n"
    tl.resumeDeletes()
    eq(tl.deleting["Tasks/c"], nil)
    eq(fake.timers, {})
    eq(fake.store["throughline.pendingDeletes"], {})
    eq(fake.pages["Tasks/c"], "- [ ] the task\nnew note\n")
    eq(fake.pages["Projects/P"], "x\n\n")
    eq(fake.notes, { { msg = '"the task" kept: it changed since its delete' } })
  end)

  test("a page that has a projection again is kept, and the delete forgotten", function()
    interrupted()
    fake.pages["Notes/n"] = "- [[Tasks/c]]\n"
    tl.resumeDeletes()
    eq(tl.deleting["Tasks/c"], nil)
    eq(fake.timers, {})
    eq(fake.store["throughline.pendingDeletes"], {})
    eq(fake.pages["Tasks/c"], "- [ ] the task\n")
    eq(noteTexts(), { '"the task" kept: it changed since its delete' })
  end)

  test("an entry without the page's text is not resumed", function()
    fake.pages["Tasks/c"] = "- [ ] the task\n"
    fake.store["throughline.pendingDeletes"] = { ["Tasks/c"] = { at = 0, title = "c", pages = {} } }
    tl.resumeDeletes()
    eq(tl.deleting["Tasks/c"], nil)
    eq(fake.store["throughline.pendingDeletes"], {})
  end)
end
