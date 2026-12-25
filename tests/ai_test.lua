-- The calls that ask nothing (for an AI over MCP): the interactive functions
-- with their answers given as arguments; what they do in SilverBullet's own
-- hidden browser without them; and which page a widget is on.
return function(t)
  local tl, fake, eq, test = t.tl, t.fake, t.eq, t.test

  local FM = "---\npageDecoration:\n  tree:\n    hide: true\n---\n"
  local GARDEN = "---\ntags: project\nstatus: active\n---\n${throughline.board()}\n\n## Tasks\n\n## Updates\n"

  -- run `fn` with every question and every move to another page an error
  local function silently(fn)
    local prompt, confirm, navigate, pick = editor.prompt, editor.confirm, editor.navigate, view.pick
    local function no() error("it asked or navigated") end
    editor.prompt, editor.confirm, editor.navigate, view.pick = no, no, no, no
    local ok, a, b = pcall(fn)
    editor.prompt, editor.confirm, editor.navigate, view.pick = prompt, confirm, navigate, pick
    if not ok then error(a, 0) end
    eq(fake.notes, {}, "notifications")
    return a, b
  end
  local function call(fn, ...)
    local args, n = { ... }, select("#", ...)
    local a, b = silently(function() return fn(table.unpack(args, 1, n)) end)
    return { a, b }
  end

  test("newProject(name) writes the page and returns its name", function()
    eq(call(tl.newProject, " Garden "), { "Projects/Garden" })
    eq(fake.pages, { ["Projects/Garden"] = GARDEN })
  end)

  test("newProject takes a configured status, or its label, and no other", function()
    eq(call(tl.newProject, "A", "Paused"), { "Projects/A" })
    eq(string.find(fake.pages["Projects/A"], "status: paused\n", 1, true) ~= nil, true)
    eq(call(tl.newProject, "B", "in progress"),
      { nil, "No project status in progress: see throughline.projectStatuses()" })
    eq(fake.pages["Projects/B"], nil)
  end)

  test("newProject starts in the first started status of a space with its own", function()
    fake.config["throughline.projectStatuses"] = {
      { status = "later", label = "Later", category = "planned" },
      { status = "on the go", label = "Running", category = "started" },
    }
    fake.config["throughline.projectFolder"] = "Areas"
    eq(call(tl.newProject, "A"), { "Areas/A" })
    eq(string.find(fake.pages["Areas/A"], "status: on the go\n", 1, true) ~= nil, true)
  end)

  test("newProject returns the reason for a bad or taken name", function()
    eq(call(tl.newProject, "a/b"), { nil, "A project name cannot contain / | [ ] # @ $ < or >" })
    fake.pages["Projects/Garden"] = "kept\n"
    eq(call(tl.newProject, "Garden"), { nil, "Projects/Garden already exists" })
    eq(fake.pages, { ["Projects/Garden"] = "kept\n" })
  end)

  test("newTask(text, project, state) writes the task page and lists it", function()
    fake.pages["Projects/Garden"] = GARDEN
    eq(call(tl.newTask, "Dig the bed [due: 2027-01-15]", "Projects/Garden", "DOING"), { "Tasks/dig-the-bed" })
    eq(fake.pages["Tasks/dig-the-bed"], FM .. "- [DOING] Dig the bed [due: 2027-01-15] [[Projects/Garden]]\n")
    eq(string.find(fake.pages["Projects/Garden"], "## Tasks\n\n- [[Tasks/dig-the-bed|Dig the bed]]\n\n## Updates", 1, true) ~= nil, true)
  end)

  test("newTask lists the task on the project its text links to", function()
    fake.pages["Projects/Garden"] = GARDEN
    eq(call(tl.newTask, "Dig [[Projects/Garden]]"), { "Tasks/dig" })
    eq(string.find(fake.pages["Projects/Garden"], "- [[Tasks/dig|Dig]]", 1, true) ~= nil, true)
  end)

  test("newTask without a state takes the first planned one", function()
    eq(call(tl.newTask, "a"), { "Tasks/a" })
    eq(fake.pages["Tasks/a"], FM .. "- [ ] a\n")
    tl.stateCache = nil
    fake.config["throughline.taskFolder"] = "Work/Items"
    fake.config["throughline.states"] = {
      { state = "NOW", label = "Now", category = "active" },
      { state = "TODO", label = "Todo", category = "planned" },
    }
    eq(call(tl.newTask, "b"), { "Work/Items/b" })
    eq(fake.pages["Work/Items/b"], FM .. "- [TODO] b\n")
    eq(call(tl.newTask, "c", nil, " "), { nil, "No state \" \". The states are \"NOW\", \"TODO\"" })
  end)

  test("newTask writes nothing for a missing project, no text or two lines", function()
    fake.pages["Notes/x"] = "plain\n"
    eq(call(tl.newTask, "a", "Projects/Nope"), { nil, "No page Projects/Nope. Give the project's full page name" })
    eq(call(tl.newTask, "a", "Notes/x"), { nil, "Notes/x is not a project" })
    eq(call(tl.newTask, " [due: 2027-01-15] "), { nil, "Give the task some text first" })
    eq(call(tl.newTask, { text = "a" }), { nil, "Use throughline.newTask(text, project, state)" })
    eq(call(tl.newProject, { name = "a" }), { nil, "Use throughline.newProject(name, status)" })
    eq(call(tl.newTask, "a\n- [ ] b"), { nil, "The task's text is one line" })
    eq(fake.pages, { ["Notes/x"] = "plain\n" })
  end)

  test("postUpdate(project, health, text) puts the update first", function()
    fake.pages["Projects/Garden"] = GARDEN .. "\n### 2020-01-01 [health: on-track]\nOld.\n"
    eq(call(tl.postUpdate, "Projects/Garden", "At risk", " Rain. "), { "Projects/Garden" })
    eq(string.match(fake.pages["Projects/Garden"], "## Updates\n\n### [%d-]+ %[health: at%-risk%]\nRain%.\n\n### 2020") ~= nil, true)
  end)

  test("postUpdate says what is missing and writes nothing", function()
    fake.pages["Projects/Garden"] = GARDEN
    local health = "The health is on-track, at-risk or off-track"
    eq(call(tl.postUpdate, "Projects/Garden", "red", "Rain."), { nil, health })
    eq(call(tl.postUpdate, "Projects/Garden", nil, "Rain."), { nil, health })
    eq(call(tl.postUpdate, "Projects/Garden", "on-track"), { nil, "Give the update some text" })
    eq(call(tl.postUpdate, nil, "on-track", "Rain."), { nil, "No page nil. Give the project's full page name" })
    eq(fake.pages["Projects/Garden"], GARDEN)
  end)

  test("deleteTaskPage(page, \"delete\") deletes at once, with its projections", function()
    fake.pages["Tasks/c"] = "- [ ] the task\n  - [ ] sub\n"
    fake.pages["Projects/P"] = "x\n\n- [[Tasks/c|c]]\n"
    fake.current = "Tasks/c"
    eq(call(tl.deleteTaskPage, "Tasks/c", "delete"), { "Tasks/c" })
    eq(fake.pages, { ["Projects/P"] = "x\n\n" })
    eq(fake.timers, {}, "nothing left to do later")
  end)

  test("deleteTaskPage(page, \"keep\") makes the subtasks tasks of their own", function()
    fake.pages["Tasks/c"] = "- [ ] the task\n  - [ ] sub\n"
    eq(call(tl.deleteTaskPage, "Tasks/c", "keep"), { "Tasks/c" })
    eq(fake.pages, { ["Tasks/sub"] = FM .. "- [ ] sub\n" })
  end)

  test("deleteTaskPage with a choice deletes only task pages", function()
    fake.pages["Notes/x"] = "- [ ] a\n"
    fake.pages["Tasks/c"] = "- [ ] c\n"
    fake.current = "Tasks/c"
    eq(call(tl.deleteTaskPage, "Notes/x", "delete"), { nil, "Notes/x is not a task page" })
    eq(call(tl.deleteTaskPage, nil, "delete"), { nil, "nil is not a task page" })
    eq(call(tl.deleteTaskPage, "Tasks/nope", "delete"), { nil, "No page Tasks/nope" })
    eq(call(tl.deleteTaskPage, "Tasks/c", true), { nil, "Say what happens to the subtasks: \"keep\" or \"delete\"" })
    eq(fake.deleted, {})
  end)

  test("in the hidden browser a call without its values says what to use", function()
    js.window.sbRuntime = { headless = true }
    local ok, err = pcall(function()
      fake.pages["Tasks/c"] = "- [ ] c\n"
      for name, args in pairs({ newTask = {}, newProject = {}, postUpdate = { "Projects/P" },
                                deleteTaskPage = { "Tasks/c" }, pickProjectStatus = {}, makeTaskPage = {} }) do
        local got = call(tl[name], table.unpack(args))
        eq(got[1], nil, name)
        eq(string.find(got[2], "^Nobody can answer a question here%. Use throughline%.%w+%(") ~= nil, true, name)
      end
      eq(fake.deleted, {})
    end)
    js.window.sbRuntime = nil
    if not ok then error(err, 0) end
  end)

  test("there, a change to the open page is saved at once", function()
    fake.pages["Projects/Garden"] = GARDEN
    fake.current = "Projects/Garden"
    local saved = 0
    editor.save = function() saved = saved + 1 end
    tl.postUpdate("Projects/Garden", "on-track", "a")
    eq(saved, 0, "in a user's browser the editor saves by itself")
    js.window.sbRuntime = { headless = true }
    local ok, err = pcall(tl.postUpdate, "Projects/Garden", "on-track", "b")
    js.window.sbRuntime = nil
    editor.save = nil
    if not ok then error(err, 0) end
    eq(saved, 1)
  end)

  test("a widget is on the page it is written on, not the open one", function()
    fake.current = "index"
    eq(t.fn.widgetPage(), "index")
    _CTX = { currentPage = { name = "Projects/Website" } }
    eq(t.fn.widgetPage(), "Projects/Website")
    -- embedded in Emb
    _CTX = { currentPage = { name = "Emb" }, sourcePage = { name = "Projects/Website" } }
    eq(t.fn.widgetPage(), "Projects/Website")
    _CTX = nil
  end)
end
