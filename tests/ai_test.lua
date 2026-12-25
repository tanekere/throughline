-- The calls that ask nothing (for an AI over MCP): the interactive functions
-- with their answers given as arguments; what they do in SilverBullet's own
-- hidden browser without them; and which page a widget is on.
return function(t)
  local tl, fake, eq, test = t.tl, t.fake, t.eq, t.test

  local FM = "---\npageDecoration:\n  tree:\n    hide: true\n---\n"
  local GARDEN = "---\ntags: project\nstatus: active\n---\n\n${throughline.board()}\n\n## Tasks\n\n## Updates\n"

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

  -- `fn` as SilverBullet runs a widget written on `page`, while `open` is open
  local function on(page, open, fn)
    fake.current = open
    _CTX = { currentPage = { name = open }, sourcePage = { name = page } }
    local ok, a = pcall(fn)
    _CTX = nil
    if not ok then error(a, 0) end
    return a
  end

  -- the task pages a board drawn by `draw` has cards for
  local function cardsOn(draw)
    local real, cards = dom, {}
    dom = setmetatable({ details = function(o)
      if o["data-page"] then table.insert(cards, o["data-page"]) end
      return real.details(o)
    end }, { __index = real })
    local ok, err = pcall(draw)
    dom = real
    if not ok then error(err, 0) end
    table.sort(cards)
    return cards
  end

  test("a board has the tasks of its project only: the page it is written on, or the one given", function()
    fake.pages["Projects/Website"] = "---\ntags: project\n---\n"
    fake.pages["Projects/Garden"] = GARDEN
    for name, links in pairs({ w = { "Projects/Website" }, g = { "Projects/Garden" }, none = {},
                               both = { "Projects/Website", "Projects/Garden" } }) do
      table.insert(fake.tasks, { tag = "task", ref = "Tasks/" .. name .. "@0", page = "Tasks/" .. name, pos = 0,
        name = name, state = " ", links = links })
    end
    local function board(project)
      return cardsOn(function() on("Projects/Website", "Emb", function() return tl.board(project) end) end)
    end
    eq(board(), { "Tasks/both", "Tasks/w" })
    eq(board("Projects/Garden"), { "Tasks/both", "Tasks/g" })
  end)

  -- the project a Focus list written on `page` starts with: its filter bar's
  -- selected option, drawn when _CTX is gone, as in SilverBullet
  local function focusStart(opts, page, open)
    local w, d, m = widget, dom, markdown
    -- an element that takes any access or call and holds nothing
    local el = { length = 0, contains = function() return false end }
    setmetatable(el, { __index = function() return el end, __call = function() return el end })
    local made, selected = {}, nil
    widget = { new = function(spec) made[#made + 1] = spec; return spec end }
    markdown = { renderToDom = function() return el end }
    dom = setmetatable({ option = function(o)
      if o.selected then selected = selected or o.value end
      return el
    end }, { __index = function() return el end })
    local ok, err = pcall(function()
      on(page, open, function() return tl.focus(opts) end).content()
      made[2].source()
    end)
    widget, dom, markdown = w, d, m
    tl.focusLast = nil
    if not ok then error(err, 0) end
    return selected
  end

  test("so does a Focus list with project = \"this\", though it is drawn later", function()
    eq(focusStart({ project = "this" }, "Projects/Website", "Emb"), "Projects/Website")
    eq(focusStart({ project = "this" }, "Projects/Website", "Projects/Website"), "Projects/Website")
    eq(focusStart({ project = "Projects/Garden" }, "Projects/Website", "Emb"), "Projects/Garden")
    -- the filter set in another project's list on the same page is not its own
    fake.store["throughline.focus:Projects/Garden#"] = "project=Projects/Garden"
    fake.store["throughline.focus:Emb#"] = "project=Projects/Garden"
    eq(focusStart({ project = "this" }, "Projects/Website", "Emb"), "Projects/Website")
    fake.store = {}
    eq(focusStart(nil, "Projects/Website", "Emb"), nil)
  end)

  -- writePage that fails for the page `name` only
  local function failFor(name, fn)
    local write = space.writePage
    space.writePage = function(page, text)
      if page == name then error("Offline", 0) end
      return write(page, text)
    end
    local ok, a = pcall(fn)
    space.writePage = write
    if not ok then error(a, 0) end
    return a
  end

  test("newTask returns the page and what is missing when it could not be listed", function()
    fake.pages["Projects/Garden"] = GARDEN
    failFor("Projects/Garden", function()
      eq(call(tl.newTask, "a", "Projects/Garden"), { "Tasks/a", "The task page exists, do not create it again. "
        .. "It is not listed on Projects/Garden (Offline): add - [[Tasks/a|a]] there" })
    end)
    eq(fake.pages["Tasks/a"], FM .. "- [ ] a [[Projects/Garden]]\n")
  end)

  test("the New task command still calls that an error", function()
    fake.pages["Projects/Garden"] = GARDEN
    fake.prompt, fake.pick = "a", "Projects/Garden"
    failFor("Projects/Garden", function() tl.newTask() end)
    eq(fake.notes, { { msg = "Could not create the task: Offline", kind = "error" } })
  end)

  test("a delete that stops halfway says what was done", function()
    fake.pages["Tasks/c"] = "- [ ] the task\n  - [ ] sub\n"
    fake.pages["Projects/P"] = "- [[Tasks/c|c]]\n"
    failFor("Projects/P", function()
      local got = call(tl.deleteTaskPage, "Tasks/c", "keep")
      eq(got[1], nil)
      eq(string.find(got[2], "Did not delete Tasks/c: Offline.", 1, true) ~= nil, true)
      eq(string.find(got[2], "Already done: created Tasks/sub.", 1, true) ~= nil, true)
    end)
    eq(fake.pages["Tasks/c"] ~= nil, true)
  end)

  test("values of another type, blank text and line breaks are refused", function()
    fake.pages["Projects/Garden"] = GARDEN
    for _, text in ipairs({ 5, {}, true, "", " \n " }) do
      eq(call(tl.postUpdate, "Projects/Garden", "on-track", text), { nil, "Give the update some text" })
    end
    eq(call(tl.deleteTaskPage, 5, "keep"), { nil, "5 is not a task page" })
    eq(select("#", tl.deleteTaskPage({}, "keep")), 2) -- plain Lua takes the number for text
    eq(call(tl.newTask, "a\rb"), { nil, "The task's text is one line" })
    eq(call(tl.newProject, "a\nb"), { nil, "A project name is one line" })
    eq(call(tl.newProject, "a\\b"), { nil, "A project name cannot contain \\" })
    eq(fake.pages, { ["Projects/Garden"] = GARDEN })
  end)

  test("newProject says which characters a Windows server cannot store", function()
    fake.failWrites = "Offline"
    local got = call(tl.newProject, "Q3: plan")
    eq(string.find(got[2], "Offline. A server on Windows cannot store", 1, true) ~= nil, true)
    eq(string.find(call(tl.newProject, "Plan")[2], "Windows", 1, true), nil)
  end)
end
