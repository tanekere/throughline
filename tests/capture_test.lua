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

  -- a project linked in another way than [[Projects/Website]]
  local FORMS = { "[[Projects/Website#Goals]]", "[[Projects/Website#Goals|goals]]", "[[Projects/Website@12]]",
    "[[Projects/Website@L3C4]]", "[[Projects/Website$goals]]", "[[/Projects/Website.md]]", "[[Projects/Website|goals]]" }

  test("New task: a link to a heading or a place in a project names the project", function()
    for i, link in ipairs(FORMS) do
      fake.pages = { ["Projects/Website"] = WEBSITE }
      eq({ tl.newTask("buy " .. link) }, { string.find(link, "|") and "Tasks/buy-goals" or "Tasks/buy" }, link)
      eq(fake.pages["Tasks/buy"] or fake.pages["Tasks/buy-goals"], FM .. "- [ ] buy " .. link .. "\n", link)
      eq(string.find(fake.pages["Projects/Website"], "\n- [[Tasks/buy", 1, true) ~= nil, true, link)
    end
    -- the same project given as well: not linked twice
    eq(tl.newTask("sell [[Projects/Website#Goals]]", "Projects/Website"), "Tasks/sell")
    eq(fake.pages["Tasks/sell"], FM .. "- [ ] sell [[Projects/Website#Goals]]\n")
  end)

  -- Make task page on the line `line` of page `on`, then the new page `name`
  local function make(on, line, name)
    fake.current = on
    editor.getCursor = function() return string.find(fake.pages[on], line, 1, true) + #line - 2 end
    editor.replaceRange = function(from, to, new)
      local s = fake.pages[on]
      fake.pages[on] = string.sub(s, 1, from) .. new .. string.sub(s, to + 1)
    end
    tl.makeTaskPage(true)
    editor.getCursor, editor.replaceRange = nil, nil
    return fake.pages["Tasks/" .. name]
  end

  test("Make task page: a link to a heading or a place in a project names the project", function()
    for i, link in ipairs(FORMS) do
      local name = string.find(link, "|") and "buy-goals" or "buy"
      fake.pages = { ["Projects/Website"] = WEBSITE, ["Notes/x"] = "- [ ] buy " .. link .. "\n" }
      eq(make("Notes/x", "buy", name), FM .. "- [ ] buy " .. link .. "\n", link)
      eq(string.find(fake.pages["Projects/Website"], "\n- [[Tasks/" .. name .. "|", 1, true) ~= nil, true, link)
    end
  end)

  test("Make task page: a project only in an attribute is linked too, as the index has no link there", function()
    fake.pages = { ["Projects/Website"] = WEBSITE, ["Notes/x"] = "- [ ] buy [project: [[Projects/Website#Goals]]]\n" }
    eq(make("Notes/x", "buy", "buy"), FM .. "- [ ] buy [project: [[Projects/Website#Goals]]] [[Projects/Website]]\n")
    eq(string.find(fake.pages["Projects/Website"], "\n- [[Tasks/buy|buy]]", 1, true) ~= nil, true)
  end)

  test("Promote: the project comes from the parent's link to a heading", function()
    fake.pages = { ["Projects/Website"] = WEBSITE, ["Tasks/p"] = "- [ ] p [[Projects/Website#Goals]]\n  - [ ] sub\n" }
    eq(make("Tasks/p", "sub", "sub"), FM .. "- [ ] sub [[Projects/Website]]\n\n[partOf: [[Tasks/p]]]\n")
    eq(string.find(fake.pages["Projects/Website"], "\n- [[Tasks/sub|sub]]", 1, true) ~= nil, true)
  end)

  -- Which project a task gets: its words, its project: attribute, its parent, its
  -- page. { page, text of the task, where it goes, the link that is added }
  local PROJECT = "---\ntags: project\n---\n"
  local OF = "[[Projects/Office move]]"
  local function rule(on, wrap, cases)
    for _, c in ipairs(cases) do
      fake.pages = { ["Projects/Website"] = PROJECT, ["Projects/Office move"] = PROJECT, ["Projects/Third"] = PROJECT }
      fake.pages[on] = (fake.pages[on] or "") .. string.gsub(wrap, "TASK", function() return "- [ ] kid " .. c[1] end)
      make(on, "kid", "kid")
      -- its name has the words of the task's further lines too
      local body = ""
      for name, text in pairs(fake.pages) do
        if string.find(name, "^Tasks/kid") then body = text end
      end
      local first = string.match(body, "%- %[ %] kid[^\n]*")
      if c[3] then
        -- the link goes at the end of the task's text, which may be a further line
        local link = " [[Projects/" .. c[3] .. "]]"
        local second = string.match(body, "%- %[ %] kid[^\n]*\n([^\n]*)") or ""
        if first and string.sub(first, -#link) == link then
          first = string.sub(first, 1, -#link - 1)
        else
          eq(string.find(second, "^%s*<!") == nil and string.sub(second, -#link) == link, true, "link added: " .. on .. " " .. c[1])
        end
      end
      eq(first, "- [ ] kid " .. c[1], on .. " " .. c[1])
      for _, name in ipairs({ "Projects/Website", "Projects/Office move", "Projects/Third" }) do
        eq(string.find(fake.pages[name], "- [[Tasks/kid", 1, true) ~= nil, name == on or name == "Projects/" .. (c[2] or ""), name .. ": " .. on .. " " .. c[1])
      end
    end
  end
  local OTHER = { "[blockedBy: " .. OF .. "]", "[see: " .. OF .. "]", "[blockedBy: [[Tasks/x]]] [see: \"" .. OF .. "\"] [due: 2027-01-01]" }

  test("a link in another attribute never decides the project", function()
    for _, attrs in ipairs(OTHER) do
      local website = { { attrs, "Website", "Website" } }
      rule("Projects/Website", "TASK\n", website)
      rule("Tasks/par", "- [ ] par [[Projects/Website]]\n  TASK\n", website)
      rule("Notes/n", "- [ ] par [[Projects/Website]]\n  TASK\n", website)
      rule("Notes/n", "TASK\n", { { attrs } })
      -- nor in the parent, or in a task beside it
      rule("Notes/n", "- [ ] par " .. attrs .. "\n  TASK\n", { { "x" , nil, nil, "kid-x" } })
      rule("Tasks/par", "- [ ] par " .. attrs .. "\n  - [ ] beside " .. OF .. "\n  TASK\n", { { "x", nil, nil, "kid-x" } })
    end
  end)

  test("the words go before project:, that before the parent, and the parent before the page", function()
    local cases = {
      { "[project: " .. OF .. "]", "Office move", "Office move" },
      { "[project: " .. OF .. "] [[Projects/Third]]", "Third" },
      { "[project: " .. OF .. "] " .. OF, "Office move" },
      { "[see: [[Projects/Third]]] [project: [[Projects/Office move#A|o]]] [blockedBy: [[Tasks/x]]]", "Office move", "Office move" },
      { "[project: [[Projects/Third]]] [project: " .. OF .. "]", "Office move", "Office move" },
    }
    rule("Projects/Website", "TASK\n", cases)
    rule("Tasks/par", "- [ ] par [[Projects/Website]]\n  TASK\n", cases)
    rule("Projects/Website", "- [ ] par [[Projects/Third]]\n  TASK\n", { { "x", "Third", "Third", "kid-x" } })
    rule("Tasks/par", "- [ ] par [project: [[Projects/Third]]]\n  TASK\n", { { "x", "Third", "Third", "kid-x" } })
    rule("Tasks/par", "- [ ] par\n  TASK\n\n[project: [[Projects/Third]]]\n", { { "x", "Third", "Third", "kid-x" } })
  end)

  test("New task and Delete keeping subtasks follow the same rule", function()
    fake.pages = { ["Projects/Website"] = PROJECT, ["Projects/Office move"] = PROJECT }
    for i, attrs in ipairs(OTHER) do
      tl.newTask("n" .. i .. " " .. attrs)
      eq(fake.pages["Tasks/n" .. i], FM .. "- [ ] n" .. i .. " " .. attrs .. "\n")
    end
    eq(fake.pages["Projects/Office move"], PROJECT)
    tl.newTask("p [project: " .. OF .. "]")
    eq(fake.pages["Tasks/p"], FM .. "- [ ] p [project: " .. OF .. "] " .. OF .. "\n")
    tl.newTask("q [project: " .. OF .. "]", "Projects/Website")
    eq(fake.pages["Tasks/q"], FM .. "- [ ] q [project: " .. OF .. "] [[Projects/Website]]\n")
    fake.pages["Tasks/par"] = "- [ ] par [[Projects/Website]]\n  - [ ] a [see: " .. OF .. "]\n  - [ ] b [project: " .. OF .. "]\n  - [ ] c [blockedBy: "
      .. OF .. "] [[Projects/Website#G]]\n"
    eq(tl.deleteTaskPage("Tasks/par", "keep"), "Tasks/par")
    eq({ fake.pages["Tasks/a"], fake.pages["Tasks/b"], fake.pages["Tasks/c"] }, {
      FM .. "- [ ] a [see: " .. OF .. "] [[Projects/Website]]\n",
      FM .. "- [ ] b [project: " .. OF .. "] " .. OF .. "\n",
      FM .. "- [ ] c [blockedBy: " .. OF .. "] [[Projects/Website#G]]\n",
    })
  end)

  test("a wrapped task: the whole text is its title, and the link goes after it", function()
    local W, NAME = "[[Projects/Website]]", "compare-each-row-against-the-list"
    fake.pages = { ["Projects/Website"] = PROJECT,
      ["Notes/n"] = "- [ ] par " .. W .. "\n  1. [ ] compare each row\n     against the list.\n\n     Second paragraph.\n  2. next\n" }
    eq(make("Notes/n", "compare", NAME), FM .. "- [ ] compare each row\n   against the list. " .. W .. "\n\n   Second paragraph.\n")
    eq(fake.pages["Notes/n"], "- [ ] par " .. W .. "\n  1. [[Tasks/" .. NAME .. "|compare each row against the list.]]\n  2. next\n")

    fake.pages = { ["Projects/Website"] = PROJECT,
      ["Tasks/p"] = "- [ ] p " .. W .. "\n  - [ ] compare each row\\\n    against the list.\n\n    More.\n" }
    tl.deleteTaskPage("Tasks/p", "keep")
    eq(fake.pages["Tasks/compare-each-row-against-the-list"],
      FM .. "- [ ] compare each row\\\n  against the list. " .. W .. "\n\n  More.\n")
    eq(string.find(fake.pages["Projects/Website"], "|compare each row against the list.]]", 1, true) ~= nil, true)
  end)

  test("a project on a further line of the task's text is the task's own", function()
    rule("Projects/Website", "TASK\n  goes on " .. OF .. "\n", { { "x", "Office move", nil, "kid-x" } })
    rule("Projects/Website", "TASK\n  - [ ] under " .. OF .. "\n", { { "x", "Website", "Website", "kid-x" } })
  end)

  test("a link in a comment or in code does not decide the project, nor stands for a link", function()
    local W = "[[Projects/Website]]"
    for _, more in ipairs({ "see `LINK` x", "<!-- was LINK -->", "<!--\n  was LINK\n  -->", "<!--\n\n  was LINK\n  -->", "`LINK`\n  <!-- [project: LINK] -->",
      "```\n  LINK\n  ```", "~~~\n  [project: LINK]\n  ~~~", "\n      LINK" }) do
      for _, link in ipairs({ OF, W }) do
        local text = string.gsub(more, "LINK", link)
        local want = { { "x", "Website", "Website", "kid-x" } }
        -- under the task, and under its parent
        rule("Projects/Website", "TASK\n  " .. text .. "\n", want)
        rule("Tasks/par", "- [ ] par " .. W .. "\n  TASK\n" .. string.gsub("  " .. text, "%f[^\n%z]", "  ") .. "\n", want)
        rule("Notes/n", "- [ ] par\n  " .. text .. "\n  TASK\n", { { "x", nil, nil, "kid-x" } })
      end
    end
    rule("Projects/Website", "TASK\n<!--\nold: " .. OF .. "\n-->\n", { { "x", "Website", "Website", "kid-x" } })
    fake.pages = { ["Projects/Website"] = PROJECT, ["Projects/Office move"] = PROJECT }
    tl.newTask("a `" .. OF .. "`")
    tl.newTask("b `" .. W .. "`", "Projects/Website")
    eq(string.match(fake.pages["Tasks/a"], "%- %[.*"), "- [ ] a `" .. OF .. "`\n")
    eq(string.match(fake.pages["Tasks/b"], "%- %[.*"), "- [ ] b `" .. W .. "` " .. W .. "\n")
  end)

  test("Delete keeping subtasks: code, comments and the notes on the page do not count", function()
    fake.pages = { ["Projects/Website"] = PROJECT, ["Projects/Office move"] = PROJECT,
      ["Tasks/p"] = "- [ ] p\n  - [ ] a\n    `" .. OF .. "`\n  - [ ] b\n    <!--\n\n    " .. OF .. "\n    -->\n  - [ ] c\n    " .. OF
        .. "\n\n## Notes\nsee [[Projects/Website]]\n" }
    tl.deleteTaskPage("Tasks/p", "keep")
    eq(string.match(fake.pages["Tasks/a"], "%- %[ %][^\n]*"), "- [ ] a")
    eq(string.match(fake.pages["Tasks/b"], "%- %[ %][^\n]*"), "- [ ] b")
    eq(string.match(fake.pages["Tasks/c"], "%- %[ %][^\n]*"), "- [ ] c")
    eq(fake.pages["Projects/Website"], PROJECT)
    eq(fake.pages["Projects/Office move"], PROJECT .. "\n## Tasks\n\n- [[Tasks/c|c]]\n")
  end)

  test("Make task page: a table right under the task stays one", function()
    local T = "| a | b |\n|---|---|\n| 1 | 2 |\n"
    fake.pages = { ["Notes/n"] = "intro\n\n- [ ] tt\n" .. T .. "\nend\n" }
    eq(make("Notes/n", "tt", "tt"), FM .. "- [ ] tt\n")
    eq(fake.pages["Notes/n"], "intro\n\n- [[Tasks/tt|tt]]\n\n" .. T .. "\nend\n")
    fake.pages = { ["Tasks/pp"] = "- [ ] pp\n  - [ ] kid1\n" .. T .. "- [ ] next\n" }
    make("Tasks/pp", "kid1", "kid1")
    eq(fake.pages["Tasks/pp"], "- [ ] pp\n  - [[Tasks/kid1|kid1]]\n\n" .. T .. "- [ ] next\n")
    fake.pages = { ["Notes/n"] = "- [ ] tt\n- [ ] uu\n" }
    make("Notes/n", "tt", "tt")
    eq(fake.pages["Notes/n"], "- [[Tasks/tt|tt]]\n- [ ] uu\n")
  end)

  test("Delete keeping subtasks: a line at the margin that a subtask goes on over is its own", function()
    local W = "[[Projects/Website]]"
    local function delete(text)
      fake.pages = { ["Projects/Website"] = PROJECT, ["Projects/Office move"] = PROJECT, ["Tasks/g"] = text }
      eq(tl.deleteTaskPage("Tasks/g", "keep"), "Tasks/g")
      return function(p) return (string.gsub(string.match(fake.pages[p], "%- %[ %].*"), "\r", "")) end
    end
    for _, eol in ipairs({ "\n", "\r\n" }) do
      local got = delete((string.gsub("- [ ] g " .. W .. "\n  - [ ] ga\nlazy words about " .. OF .. "\n  - [ ] gb\nsee " .. W
        .. " for more\n  - [ ] gc\nplain\n", "\n", eol)))
      eq(got("Tasks/ga"), "- [ ] ga\nlazy words about " .. OF .. "\n")
      eq(got("Tasks/gb"), "- [ ] gb\nsee " .. W .. " for more\n")
      eq(got("Tasks/gc"), "- [ ] gc " .. W .. "\nplain\n")
      eq(fake.pages["Projects/Office move"], PROJECT .. "\n## Tasks\n\n- [[Tasks/ga|ga]]\n")
      eq(fake.pages["Projects/Website"], PROJECT .. "\n## Tasks\n\n- [[Tasks/gb|gb]]\n- [[Tasks/gc|gc]]\n")
    end
    -- no line of it, so it does not decide either
    local got = delete("- [ ] g " .. W .. "\n  - [ ] ga\n| " .. OF .. " | b |\n|---|---|\n")
    eq(got("Tasks/ga"), "- [ ] ga " .. W .. "\n")
  end)

  test("Promote reads the notes on the page, but not the other subtasks", function()
    local third = { { "x", "Third", "Third", "kid-x" } }
    rule("Tasks/par", "- [ ] par\n  TASK\n\n## Notes\nsee [[Projects/Third]]\n", third)
    rule("Tasks/par", "- [ ] par\n  - [ ] sib " .. OF .. "\n    more " .. OF .. "\nand " .. OF .. "\n    - under " .. OF
      .. "\n\n      far " .. OF .. "\n  TASK\n  - [ ] last " .. OF .. "\n\n- [ ] other\n  " .. OF .. "\n\nsee [[Projects/Third]]\n", third)
    rule("Tasks/par", "- [ ] par\n  - note [[Projects/Third]]\n  TASK\n", third)
    rule("Notes/n", "## H " .. OF .. "\ntext\n  TASK\n", { { "x", nil, nil, "kid-x" } })
    rule("Tasks/par", "- [ ] par\n  TASK\n\n<!-- " .. OF .. " -->\n\n```\n" .. OF .. "\n```\n", { { "x", nil, nil, "kid-x" } })
  end)

  test("a task that links a heading of a project is one of the project's", function()
    fake.pages["Projects/Website"] = WEBSITE
    for i, link in ipairs({ "Projects/Website#Goals", "Projects/Website@12", "Projects/Website", "Projects/Websites#Goals" }) do
      fake.tasks[i] = { tag = "task", page = "Tasks/" .. i, pos = 0, state = " ", name = "t", links = { link } }
    end
    eq(#tl.sources("Projects/Website"), 3)
    eq(t.fn.projectData("2026-12-25")[1].total, 3)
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
