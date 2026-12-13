-- Capturing a task from any page (#18) and the demo project (#23).
return function(t)
  local tl, fake, eq, test = t.tl, t.fake, t.eq, t.test

  local FM = "---\npageDecoration:\n  tree:\n    hide: true\n---\n"
  local WEBSITE = "---\ntags: project\n---\n${throughline.board()}\n\n## Tasks\n\n- [[Tasks/a|a]]\n\n## Notes\n"

  test("New task offers No project first, then the projects", function()
    fake.pages["Projects/Website"] = WEBSITE
    fake.pages["Projects/Garden"] = "---\ntags: project\n---\n"
    fake.pages["Notes/x"] = "plain\n"
    fake.prompt = "buy seeds"
    tl.newTask()
    local names = {}
    for _, r in ipairs(fake.picked) do names[#names + 1] = r.name end
    eq(names, { "No project", "Projects/Garden", "Projects/Website" })
  end)

  test("New task with No project writes only the task page and stays put", function()
    fake.pages["Notes/x"] = "plain\n"
    fake.current = "Notes/x"
    fake.prompt = "  call the plumber "
    fake.pick = "No project"
    tl.newTask()
    eq(fake.pages, {
      ["Notes/x"] = "plain\n",
      ["Tasks/call-the-plumber"] = FM .. "- [ ] call the plumber\n",
    })
    eq(fake.current, "Notes/x")
  end)

  test("New task with a project links it and adds the projection to the list", function()
    fake.pages["Projects/Website"] = WEBSITE
    fake.pages["Tasks/a"] = FM .. "- [ ] a [[Projects/Website]]\n"
    fake.current = "Notes/x"
    fake.pages["Notes/x"] = "plain\n"
    fake.prompt = "write the [[Notes/x|about]] page"
    fake.pick = "Projects/Website"
    tl.newTask()
    eq(fake.pages["Tasks/write-the-about-page"],
      FM .. "- [ ] write the [[Notes/x|about]] page [[Projects/Website]]\n")
    eq(fake.pages["Projects/Website"],
      "---\ntags: project\n---\n${throughline.board()}\n\n## Tasks\n\n- [[Tasks/a|a]]\n"
      .. "- [[Tasks/write-the-about-page|write the about page]]\n\n## Notes\n")
    eq(fake.pages["Notes/x"], "plain\n")
    eq(fake.current, "Notes/x")
  end)

  test("New task takes a free name", function()
    fake.pages["Tasks/x"] = "taken\n"
    fake.prompt = "x"
    fake.pick = "No project"
    tl.newTask()
    eq(fake.pages["Tasks/x-2"], FM .. "- [ ] x\n")
  end)

  test("New task writes nothing when either question is dismissed or blank", function()
    fake.pages["Projects/Website"] = WEBSITE
    fake.prompt = nil
    tl.newTask()
    fake.prompt = "   "
    tl.newTask()
    fake.prompt = "something"
    fake.pick = nil
    tl.newTask()
    eq(fake.pages, { ["Projects/Website"] = WEBSITE })
  end)

  test("New task refuses text that is only a link, like Make task page", function()
    fake.pages["Notes/x"] = "plain\n"
    fake.prompt = "[[Notes/x]]"
    fake.pick = "No project"
    tl.newTask()
    eq(fake.pages, { ["Notes/x"] = "plain\n" })
    eq(fake.notes[1], { msg = "Give the task some text first", kind = "error" })
  end)

  test("the demo project: a project page, its task pages, and it opens", function()
    tl.createDemoProject()
    local project = "Projects/Throughline demo"
    local text = fake.pages[project]
    eq(text ~= nil, true, "project page")
    eq(string.match(text, "^%-%-%-\ntags: project\nstatus: active\n%-%-%-\n") ~= nil, true, "frontmatter")
    eq(string.find(text, "${throughline.board()}", 1, true) ~= nil, true, "board")
    eq(string.match(text, "\n### %d%d%d%d%-%d%d%-%d%d %[health: on%-track%]\n") ~= nil, true, "update")
    eq(fake.current, project)
    -- every task page is in the demo's folder, links the project, and is listed
    local tasks, states = 0, {}
    for name, body in pairs(fake.pages) do
      if name ~= project then
        tasks = tasks + 1
        eq(string.sub(name, 1, #"Tasks/Throughline demo/"), "Tasks/Throughline demo/", name)
        eq(string.sub(body, 1, #FM), FM, name)
        local state = string.match(body, "\n%- %[([^%]]*)%] [^\n]*%[%[" .. "Projects/Throughline demo%]%]")
        eq(state ~= nil, true, name .. " links the project")
        states[state] = true
        eq(string.find(text, "\n- [[" .. name .. "|", 1, true) ~= nil, true, name .. " is listed")
      end
    end
    eq(tasks >= 4, true, "a few tasks")
    eq(states, { [" "] = true, ["x"] = true, DOING = true, BLOCKED = true, BACKLOG = true })
    -- a blocker that exists, dates, subtasks
    local all = table.concat((function()
      local out = {}
      for _, body in pairs(fake.pages) do out[#out + 1] = body end
      return out
    end)(), "\n")
    local blocker = string.match(all, "%[blockedBy: %[%[([^%]]+)%]%]%]")
    eq(fake.pages[blocker] ~= nil, true, "blocker exists")
    eq(string.find(all, "[due: ", 1, true) ~= nil, true, "a due date")
    eq(string.find(all, "[scheduled: ", 1, true) ~= nil, true, "a scheduled date")
    eq(string.find(all, "\n  - [x] ", 1, true) ~= nil, true, "a subtask")
  end)

  test("the demo project follows the folder settings", function()
    fake.config["throughline.projectFolder"] = "Areas"
    fake.config["throughline.taskFolder"] = "Todo"
    tl.createDemoProject()
    eq(fake.current, "Areas/Throughline demo")
    for name, body in pairs(fake.pages) do
      if name ~= "Areas/Throughline demo" then
        eq(string.sub(name, 1, #"Todo/Throughline demo/"), "Todo/Throughline demo/", name)
        eq(string.find(body, "[[Areas/Throughline demo]]", 1, true) ~= nil, true, name)
      end
    end
  end)

  test("the demo project never writes over an existing page", function()
    fake.pages["Projects/Throughline demo"] = "mine\n"
    tl.createDemoProject()
    eq(fake.pages, { ["Projects/Throughline demo"] = "mine\n" })
    eq(fake.notes[1].kind, "error")
    fake.reset()
    tl.createDemoProject()
    local name
    for k in pairs(fake.pages) do
      if string.find(k, "^Tasks/") then name = k end
    end
    fake.pages = { [name] = "mine\n" }
    tl.createDemoProject()
    eq(fake.pages, { [name] = "mine\n" })
  end)
end
