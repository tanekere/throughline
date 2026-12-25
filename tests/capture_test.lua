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

  test("New task refuses text that is only a link to a project, like Make task page", function()
    fake.pages["Projects/x"] = "plain\n"
    fake.prompt = "[[Projects/x]]"
    fake.pick = "No project"
    tl.newTask()
    eq(fake.pages, { ["Projects/x"] = "plain\n" })
    eq(fake.notes[1], { msg = "Give the task some text first", kind = "error" })
  end)

  test("New task takes text that is only a link to a page that is no project", function()
    fake.pages["People/Bob"] = "plain\n"
    fake.prompt = "[[People/Bob]]"
    fake.pick = "No project"
    tl.newTask()
    eq(string.match(fake.pages["Tasks/bob"] or "", "%- %[ %].*"), "- [ ] [[People/Bob]]\n")
  end)

  test("New task refuses text that is only an embed", function()
    fake.prompt = "![[shot.png]]"
    fake.pick = "No project"
    tl.newTask()
    eq(fake.pages, {})
    eq(fake.notes[1], { msg = "Give the task some text first", kind = "error" })
  end)

  test("the demo: four projects, their task pages, and it opens Build Silverlineish", function()
    tl.createDemoProject()
    local main = "Projects/Build Silverlineish"
    eq(fake.current, main)
    local projects, statuses, health = {}, {}, {}
    for name, body in pairs(fake.pages) do
      local status = string.match(body, "^%-%-%-\ntags: project\nstatus: (%a+)\n%-%-%-\n")
      if status then
        projects[#projects + 1] = name
        statuses[status] = true
        eq(string.find(body, "${throughline.board()}", 1, true) ~= nil, true, name .. " board")
        for h in string.gmatch(body, "\n### %d%d%d%d%-%d%d%-%d%d %[health: ([%a-]+)%]\n") do health[h] = true end
      end
    end
    table.sort(projects)
    eq(projects, { main, "Projects/Garden shed", "Projects/Launch party", "Projects/User guide" })
    eq(statuses, { active = true, paused = true, done = true })
    eq(health, { ["on-track"] = true, ["at-risk"] = true, ["off-track"] = true })
    -- every task page is in the demo's folder, links one project, and is listed there
    local states = {}
    for name, body in pairs(fake.pages) do
      if string.find(name, "^Tasks/") then
        eq(string.sub(name, 1, #"Tasks/Demo/"), "Tasks/Demo/", name)
        eq(string.sub(body, 1, #FM), FM, name)
        local state, project = string.match(body, "^%-%-%-.-\n%-%-%-\n%- %[([^%]]*)%] [^\n]-%[%[(Projects/[^%]]+)%]%]")
        eq(state ~= nil, true, name .. " links a project")
        states[state] = true
        eq(string.find(fake.pages[project], "\n- [[" .. name .. "|", 1, true) ~= nil, true, name .. " is listed")
      end
    end
    eq(states, { [" "] = true, x = true, DOING = true, BLOCKED = true, BACKLOG = true,
      WAITING = true, CANCELLED = true })
    -- a blocker that exists, dates, progress, subtasks, time
    local all = {}
    for _, body in pairs(fake.pages) do all[#all + 1] = body end
    all = table.concat(all, "\n")
    local blocker = string.match(all, "%[blockedBy: %[%[([^%]]+)%]%]%]")
    eq(fake.pages[blocker] ~= nil, true, "blocker exists")
    for _, attr in ipairs({ "[due: ", "[scheduled: ", "[progress: ", "[time: ", "\n  - [x] " }) do
      eq(string.find(all, attr, 1, true) ~= nil, true, attr)
    end
  end)

  test("the demo follows the folder settings", function()
    fake.config["throughline.projectFolder"] = "Areas"
    fake.config["throughline.taskFolder"] = "Todo"
    tl.createDemoProject()
    eq(fake.current, "Areas/Build Silverlineish")
    for name, body in pairs(fake.pages) do
      if string.find(name, "^Todo/") then
        eq(string.sub(name, 1, #"Todo/Demo/"), "Todo/Demo/", name)
        eq(string.find(body, "[[Areas/", 1, true) ~= nil, true, name)
      else
        eq(string.sub(name, 1, #"Areas/"), "Areas/", name)
      end
    end
  end)

  test("the demo never writes over an existing page", function()
    tl.createDemoProject()
    local names = {}
    for k in pairs(fake.pages) do names[#names + 1] = k end
    for _, name in ipairs(names) do
      fake.reset()
      fake.pages = { [name] = "mine\n" }
      tl.createDemoProject()
      eq(fake.pages, { [name] = "mine\n" }, name)
      eq(fake.notes[1].kind, "error")
    end
  end)
end
