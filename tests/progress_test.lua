-- What counts towards a task's progress: the subtasks on its page and the task
-- pages whose partOf names it (B19).
return function(t)
  local tl, fn, eq, test, fake = t.tl, t.fn, t.eq, t.test, t.fake

  -- a task page with its nested tasks: { "x", " " } are their states
  local function page(name, state, nested, partOf)
    table.insert(fake.tasks, { tag = "task", ref = name .. "@0", page = name, pos = 0, name = name, state = state })
    for i, s in ipairs(nested or {}) do
      local sub = type(s) == "table" and s or { name = "s" .. i, state = s }
      table.insert(fake.tasks, { tag = "task", ref = name .. "@" .. i, page = name, pos = i, name = sub.name,
        state = sub.state, parent = name .. "@0" })
    end
    fake.partOf[name] = partOf
  end
  local function progress(name) return fn.taskProgress(nil, fn.subtasksByPage()[name]) end
  local function count(name) return #(fn.subtasksByPage()[name] or {}) end

  test("without promoted subtasks nothing changes", function()
    page("Tasks/a", " ", { "x", " ", " ", "CANCELLED" })
    page("Tasks/b", " ")
    eq({ progress("Tasks/a"), count("Tasks/a"), progress("Tasks/b") }, { 33, 4, nil })
  end)

  test("a promoted subtask counts as one on the page", function()
    page("Tasks/p", " ", { " " })
    page("Tasks/c", "x", nil, "[[Tasks/p]]")
    eq(progress("Tasks/p"), 50)
    page("Tasks/d", "CANCELLED", nil, "[[Tasks/p]]")
    eq(progress("Tasks/p"), 50)
    page("Tasks/e", "DOING", nil, "[[Tasks/p]]")
    eq(progress("Tasks/p"), 33)
    eq(fn.taskProgress(80, fn.subtasksByPage()["Tasks/p"]), 80)
    eq(progress("Tasks/c"), nil)
  end)

  test("all subtasks promoted, and only cancelled ones", function()
    page("Tasks/p", " ")
    page("Tasks/c", "x", nil, "[[Tasks/p]]")
    eq(progress("Tasks/p"), 100)
    page("Tasks/q", " ")
    page("Tasks/d", "CANCELLED", nil, "[[Tasks/q]]")
    eq(progress("Tasks/q"), nil)
  end)

  test("promoting changes no progress, however deep the subtask is", function()
    page("Tasks/p", " ", { "x", " ", "x", " " })
    local before = progress("Tasks/p")
    fake.tasks = {}
    page("Tasks/p", " ", { "x" })
    page("Tasks/c", " ", { "x" }, "[[Tasks/p]]")
    page("Tasks/cc", " ", nil, "[[Tasks/c]]")
    eq({ before, progress("Tasks/p"), count("Tasks/p"), progress("Tasks/c") }, { 50, 50, 4, 50 })
  end)

  test("a task that is part of itself, and loops", function()
    page("Tasks/s", "x", { " " }, "[[Tasks/s]]")
    eq({ progress("Tasks/s"), count("Tasks/s") }, { 0, 1 })
    page("Tasks/a", "x", nil, "[[Tasks/b]]")
    page("Tasks/b", " ", nil, "[[Tasks/a]]")
    page("Tasks/out", " ", nil, "[[Tasks/a]]")
    eq({ count("Tasks/a"), progress("Tasks/a"), count("Tasks/b"), progress("Tasks/b") }, { 2, 0, 2, 50 })
  end)

  test("partOf in every form, and odd values", function()
    page("Tasks/p", " ")
    -- as the index has them: a link is a list in a list, which SilverBullet
    -- writes as {{Tasks/p}}; plain Lua cannot write the inner one
    local forms = { { "{Tasks/p}" }, { "{Tasks/p|The p}" }, "[[Tasks/p]]", "[[Tasks/p|P]]", "Tasks/p", { "[[Tasks/p]]", "Tasks/z" },
      { "{Tasks/p#Notes}" }, "[[Tasks/p#Notes|n]]" }
    for i, v in ipairs(forms) do page("Tasks/f" .. i, "x", nil, v) end
    for i, v in ipairs({ 5, true, false, "", "next week", {}, { a = 1 }, "[[Tasks/gone]]", "[[Projects/P]]" }) do
      page("Tasks/o" .. i, " ", nil, v)
    end
    eq({ count("Tasks/p"), progress("Tasks/p") }, { #forms, 100 })
  end)

  test("partOf on the task's own line counts, on a nested one not", function()
    page("Tasks/p", " ", { " " })
    page("Tasks/c", "x", { " " })
    fake.tasks[3].partOf = { "{Tasks/p}" }
    eq({ progress("Tasks/p"), count("Tasks/p") }, { 33, 3 })
    fake.tasks[3].partOf, fake.tasks[4].partOf = nil, { "{Tasks/p}" }
    eq(count("Tasks/p"), 1)
  end)

  test("a page of notes with partOf, or a task outside the task folder, does not count", function()
    page("Tasks/p", " ", { " " })
    fake.partOf["Tasks/notes"] = "[[Tasks/p]]"
    page("Notes/n", "x", nil, "[[Tasks/p]]")
    eq(count("Tasks/p"), 1)
  end)

  test("a nested task that is only a link to the promoted page counts once", function()
    page("Tasks/p", " ", { { name = "[[Tasks/c|c]]", state = " " }, { name = "ask about [[Tasks/c]]", state = " " }, { name = "[[Tasks/z]]", state = " " } })
    page("Tasks/c", "x", nil, "[[Tasks/p]]")
    eq({ count("Tasks/p"), progress("Tasks/p") }, { 3, 33 })
  end)

  test("also with a link to its project, but not with other text", function()
    page("Tasks/p", " ", { { name = "[[Tasks/c|c]] [[Projects/P]]", state = " " }, { name = "[[Tasks/c|c]] again", state = " " } })
    page("Tasks/c", "x", nil, "[[Tasks/p]]")
    eq({ count("Tasks/p"), progress("Tasks/p") }, { 2, 50 })
  end)

  test("partOf is asked for in a listener, so a board does not wait on every page", function()
    page("Tasks/p", " ")
    page("Tasks/c", "x", nil, "[[Tasks/p]]")
    local dispatch, asked = event.dispatch, 0
    event.dispatch = function(name, data)
      if name == "throughline:partOf" then asked = asked + 1 end
      return dispatch(name, data)
    end
    local got = progress("Tasks/p")
    -- and without an answer it asks itself
    event.dispatch = function() return {} end
    local direct = progress("Tasks/p")
    event.dispatch = dispatch
    eq({ asked, got, direct }, { 1, 100, 100 })
  end)

  test("a page being deleted does not count, and a state just written does", function()
    page("Tasks/p", " ", { " " })
    page("Tasks/c", " ", nil, "[[Tasks/p]]")
    fake.pages["Tasks/c"] = "- [ ] c\n"
    tl.setTaskPageState("Tasks/c", "x")
    eq(progress("Tasks/p"), 50)
    tl.deleting["Tasks/c"] = true
    eq(progress("Tasks/p"), 0)
    tl.deleting["Tasks/c"] = nil
    eq(progress("Tasks/p"), 50)
  end)

  test("custom states count by their category", function()
    fake.config["throughline.states"] = {
      { state = " ", label = "Open", category = "planned" },
      { state = "SHIPPED", label = "Shipped", category = "done" },
      { state = "NO", label = "No", category = "cancelled" },
    }
    page("Tasks/p", " ", { " " })
    page("Tasks/c", "SHIPPED", nil, "[[Tasks/p]]")
    page("Tasks/d", "NO", nil, "[[Tasks/p]]")
    eq(progress("Tasks/p"), 50)
  end)

  test("the project's own numbers do not change", function()
    fake.pages["Projects/P"] = "---\ntags: project\n---\n"
    page("Tasks/p", " ")
    page("Tasks/c", "x", nil, "[[Tasks/p]]")
    for _, o in ipairs(fake.tasks) do o.links = { "Projects/P" } end
    local d = fn.projectData("2026-12-25")[1]
    eq({ d.total, d.done, d.progress }, { 2, 1, 50 })
  end)

  test("done by a done: attribute counts as done, on the page and promoted", function()
    page("Tasks/p", " ", { " ", " ", " ", "CANCELLED" })
    fake.tasks[2].done = "2026-12-01"
    fake.tasks[3].done = false
    fake.tasks[5].done = "2026-12-01"
    eq(progress("Tasks/p"), 33)
    page("Tasks/c", "DOING", nil, "[[Tasks/p]]")
    fake.tasks[6].done = "2026-12-01"
    eq(progress("Tasks/p"), 50)
    eq({ tl.isFinished("Tasks/c"), tl.isFinished("Tasks/p"), tl.isFinished("Tasks/none") }, { true, false, false })
  end)

  test("a promoted subtask opened again counts as open before the index has it", function()
    page("Tasks/p", " ", { " " })
    page("Tasks/c", "x", nil, "[[Tasks/p]]")
    fake.tasks[3].done = true -- the index's flag for [x]
    fake.pages["Tasks/c"] = "- [x] c\n"
    eq(progress("Tasks/p"), 50)
    tl.setTaskPageState("Tasks/c", " ")
    eq({ progress("Tasks/p"), tl.isFinished("Tasks/c") }, { 0, false })
  end)

  test("only the subtasks in the task's own list item count (E13)", function()
    page("Tasks/p", " ", { "x", " ", "x", "x" })
    -- the first two are in the item, the others under another one on the page
    fake.tasks[1].range = { 0, 3 }
    eq({ progress("Tasks/p"), count("Tasks/p") }, { 50, 2 })
    -- a list above the task
    fake.tasks[1].pos, fake.tasks[1].ref, fake.tasks[1].range = 2, "Tasks/p@2", { 2, 9 }
    table.remove(fake.tasks, 3)
    eq(count("Tasks/p"), 2)
    -- a range that is none, from an attribute of that name
    fake.tasks[1].range = "x"
    eq(count("Tasks/p"), 3)
    fake.tasks[1].range = { "a", "b" }
    eq(count("Tasks/p"), 3)
    page("Tasks/c", "x", { " " }, "[[Tasks/p]]")
    fake.tasks[1].range = { 2, 4 }
    eq(count("Tasks/p"), 3)
  end)

  test("a nested link to a heading of the promoted page counts once", function()
    page("Tasks/p", " ", { { name = "[[Tasks/c#Notes]]", state = " " }, { name = "[[Tasks/c#Notes|c]] [[Projects/P]]", state = " " } })
    page("Tasks/c", "x", nil, "[[Tasks/p]]")
    eq({ count("Tasks/p"), progress("Tasks/p") }, { 1, 100 })
  end)
end
