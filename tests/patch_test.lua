-- What is kept of the index between draws (tl.indexed), and a Focus list that is brought
-- up to date page by page (tl.focusPatch): it must be the list made from nothing.
return function(t)
  local tl, fn, fake, eq, test = t.tl, t.fn, t.fake, t.eq, t.test
  local D = os.date("%Y-%m-%d")
  local function day(n) return fn.addDays(D, n) end
  local function task(page, pos, name, state, more)
    local o = { tag = "task", ref = page .. "@" .. pos, page = page, pos = pos, name = name, text = name, state = state, links = {}, tags = {} }
    for k, v in pairs(more or {}) do o[k] = v end
    return o
  end
  local function indexed(page) event.dispatch("page:indexed", page) end
  -- the tasks on `page` become `list`, and SilverBullet has indexed it
  local function put(page, list, quiet)
    local all = {}
    for _, o in ipairs(fake.tasks) do if o.page ~= page then table.insert(all, o) end end
    for _, o in ipairs(list) do table.insert(all, o) end
    fake.tasks = all
    if not quiet then indexed(page) end
  end
  local function keep() tl.knownFor = 300 end
  -- what a list shows, all of it
  local function shown(data)
    local counts, used = {}, {}
    for k, n in pairs(data.index.sections) do counts[k] = n end
    for what, set in pairs(data.used) do
      local names = {}
      for k in pairs(set) do table.insert(names, k) end
      table.sort(names)
      used[what] = names
    end
    -- a row that only moved keeps its name, which the tree goes by
    local rows = {}
    for i, r in ipairs(data.rows) do
      rows[i] = fake.copy(r)
      if r.page and not r.source then rows[i].name = string.match(r.name, "^[^\t]*\t") .. r.ref end
      eq(r.isFolder or data.byName[r.name] == r and data.entries[r.name].row == r, true, r.name)
    end
    return { rows = rows, total = data.index.total, counts = counts, used = used, choices = data.choices }
  end
  -- brought up to date, `data` is the list made from nothing
  local function same(data, what)
    local new = tl.focusPatch(data)
    eq(new ~= nil, true, (what or "") .. " patched")
    local made = tl.known.task.made
    local fresh = fn.focusData()
    eq(tl.known.task.made, made)
    eq(shown(new), shown(fresh), what)
    tl.known = {} -- and from the index itself
    eq(shown(new), shown(fn.focusData()), what)
    for name, e in pairs(new.entries) do
      eq(e.row == new.byName[name] and e.t.pos == e.row.pos and e.t.name == e.row.text, true, "entry of " .. name)
      local there = false
      for _, m in ipairs(e.mates) do there = there or m == e.t end
      eq(there, true, "the task is among those of its page")
    end
    return fn.focusData()
  end

  test("the index is asked once, then only for pages indexed since", function()
    keep()
    fake.tasks = { task("J", 0, "one", " "), task("J", 20, "two", " "), task("Tasks/a", 0, "a", " ") }
    fake.asked = 0
    eq(#tl.sources(nil), 1)
    fn.focusData()
    eq(#tl.findRows(), 3)
    eq(fake.asked, 1)
    eq(tl.storedOk, true)
    put("Tasks/a", { task("Tasks/a", 0, "a", "DOING") })
    eq(tl.sources(nil)[1].state, "DOING")
    eq(fake.asked, 1)
    -- one it was not told of
    put("Tasks/a", { task("Tasks/a", 0, "a", "x") }, true)
    eq(tl.sources(nil)[1].state, "DOING")
    tl.knownFor = 0
    eq(tl.sources(nil)[1].state, "x")
  end)

  test("where SilverBullet keeps its index in another way, the index is asked", function()
    keep()
    fake.noStore = true
    fake.tasks = { task("J", 0, "one", " "), task("J", 20, "two", " "), task("Tasks/a", 0, "a", " ") }
    fake.asked = 0
    tl.sources(nil)
    eq(tl.storedOk, false)
    put("Tasks/a", { task("Tasks/a", 0, "a", "DOING"), task("Tasks/a", 9, "s", " ", { parent = "Tasks/a@0" }) })
    put("J", {})
    eq(tl.sources(nil)[1].state, "DOING")
    eq(#tl.allOf("task"), 2)
    eq(fake.asked, 2)
    fake.noStore = nil
  end)

  test("the tasks kept are not altered by what Throughline just wrote", function()
    keep()
    fake.pages["Tasks/a"] = "- [x] a\n"
    fake.tasks = { task("Tasks/a", 0, "a", "x", { done = true }), task("Tasks/a", 9, "s", " ", { due = D, parent = "Tasks/a@0" }) }
    tl.sources(nil)
    tl.setTaskPageState("Tasks/a", " ")
    local got = tl.sources(nil)[1]
    eq({ got.state, got.done }, { " ", false })
    eq({ fn.focusData().index.total, tl.findRows()[1].closed }, { 2, false })
    -- put back by hand
    fake.pages["Tasks/a"] = "- [x] a\n"
    got = tl.sources(nil)[1]
    eq({ got.state, got.done }, { "x", true })
    eq(fn.focusData().index.total, 1)
  end)

  test("a page that is deleted, or put back, is so in every list at once", function()
    keep()
    fake.tasks = { task("J", 0, "one", " "), task("Tasks/a", 0, "a", " ") }
    local data = fn.focusData()
    event.dispatch("file:deleted", "Tasks/a.md") -- the index still has its task
    eq(#tl.sources(nil), 0)
    data = tl.focusPatch(data)
    eq({ data.index.total, #data.rows }, { 1, 2 })
    tl.known = {}
    eq(#tl.sources(nil), 0)
    data = fn.focusData()
    indexed("Tasks/a")
    eq(#tl.sources(nil), 1)
    same(data, "put back")
    -- in the time its delete can be undone
    data = fn.focusData()
    tl.deleting["Tasks/a"] = true
    data = same(data, "deleting")
    eq(data.index.total, 1)
    tl.deleting["Tasks/a"] = nil
    eq(same(data, "undone").index.total, 2)
  end)

  test("a list whose tasks only moved stays the same list, with their new places", function()
    keep()
    local function twins(a, b) return { task("J", a, "same", " ", { due = D }), task("J", b, "same", " ", { due = D }), task("J", b + 30, "two", "DOING") } end
    fake.tasks = twins(0, 20)
    local data = fn.focusData()
    eq(tl.focusPatch(data) == data, true)
    -- lines above them, exactly as long as the two are apart
    put("J", twins(20, 40))
    eq(tl.focusPatch(data) == data, true)
    local first, second = data.entries["today\tJ@0"], data.entries["today\tJ@20"]
    eq({ first.row.ref, second.row.ref }, { "J@20", "J@40" })
    eq({ tl.twinsOf(first.mates, first.t.pos).nth, tl.twinsOf(second.mates, second.t.pos).nth }, { 1, 2 })
    -- not looked at since: a row still tells where its task is now
    put("J", twins(40, 60))
    eq({ tl.placeNow(first), tl.placeNow(second) }, { "J@40", "J@60" })
    -- one of them goes: neither can be told any more by its place
    put("J", { task("J", 40, "same", " ", { due = D }) })
    eq(tl.placeNow(second), "J@40")
  end)

  test("the list before keeps telling which of two tasks with one text a row is for", function()
    keep()
    fake.pages["J"] = "- [ ] same\n- [ ] same\n- [ ] other\n"
    fake.tasks = { task("J", 0, "same", " "), task("J", 11, "same", " "), task("J", 22, "other", " ") }
    local data = fn.focusData()
    local second = data.entries["later\tJ@11"]
    -- a line of that length above, and another task done: the page's rows are new ones
    fake.pages["J"] = "- [ ] line\n- [ ] same\n- [ ] same\n- [x] other\n"
    put("J", { task("J", 0, "line", " "), task("J", 11, "same", " "), task("J", 22, "same", " "), task("J", 33, "other", "x") })
    local new = tl.focusPatch(data)
    eq(new ~= data, true)
    eq({ second.t.pos, tl.twinsOf(second.mates, second.t.pos).nth }, { 11, 2 })
    eq(tl.setTaskStateAt("J", second.row.pos, "same", "DOING", nil, nil, tl.twinsOf(second.mates, second.t.pos)), " ")
    eq(fake.pages["J"], "- [ ] line\n- [ ] same\n- [DOING] same\n- [x] other\n")
  end)

  test("what makes the whole list new: another day, a project, the index asked again", function()
    keep()
    fake.pages["P"] = "notes\n"
    fake.tasks = { task("J", 0, "one", " ", { links = { "P" } }) }
    local data = fn.focusData()
    indexed("P")
    eq(tl.focusPatch(data) == data, true)
    fake.pages["P"] = "---\ntags: project\n---\n"
    indexed("P")
    eq(tl.focusPatch(data), nil)
    data = fn.focusData()
    eq(data.used.projects, { P = true })
    fake.pages["P"] = "notes\n"
    indexed("P")
    eq(tl.focusPatch(data), nil)
    data = fn.focusData()
    tl.known = {}
    eq(tl.focusPatch(data), nil)
    data = fn.focusData()
    data.from.now = day(-1)
    eq(tl.focusPatch(data), nil)
    data = fn.focusData()
    for i = 1, 60 do indexed("page" .. i) end
    eq(tl.focusPatch(data), nil)
  end)

  test("any change to any page: the patched list is the list made from nothing", function()
    keep()
    fake.pages["Projects/P"], fake.pages["Projects/Q"] = "---\ntags: project\n---\n", "---\ntags: project\n---\n"
    local seed = 7
    local function rnd(n) seed = (seed * 16807) % 2147483647; return seed % n + 1 end
    local function one(list) return list[rnd(#list)] end
    local pages = { "J", "K", "top", "Tasks/a", "Tasks/b", "Tasks/c", "Projects/P", "Library/L", "Deep/er/page" }
    local function make(page)
      local out, pos = {}, rnd(3) * 5
      for i = 1, rnd(5) - 1 do
        local due = one({ false, false, day(-3), D, day(3), day(20), "2026-1-5", "next week" })
        table.insert(out, task(page, pos, one({ "same", "same", "plan **it**", "call Sam", "a [[Projects/P]]", "z", "" }),
          one({ " ", " ", "DOING", "WAITING", "BACKLOG", "x", "CANCELLED", "ODD" }), {
            due = due or nil, scheduled = one({ false, false, false, day(-1), day(5) }) or nil,
            links = one({ {}, {}, { "Projects/P" }, { "Projects/Q", "Projects/P" } }),
            tags = one({ {}, {}, { "home" }, { "home", "x y" } }), ["repeat"] = one({ false, false, "weekly" }) or nil,
            blockedBy = one({ false, false, "[[Tasks/a]]" }) or nil,
            parent = i > 1 and one({ false, page .. "@0" }) or nil }))
        pos = pos + rnd(3) * 10
      end
      return out
    end
    for _, page in ipairs(pages) do put(page, make(page)) end
    local data = fn.focusData()
    for round = 1, 150 do
      for _ = 1, rnd(3) do
        local page, how = one(pages), rnd(6)
        if how == 1 then -- only moved
          local list = {}
          for _, o in ipairs(fake.tasks) do if o.page == page then table.insert(list, fake.copy(o)) end end
          for _, o in ipairs(list) do o.pos = o.pos + 10; o.ref = page .. "@" .. o.pos end
          put(page, list)
        elseif how == 2 then
          event.dispatch("file:deleted", page .. ".md")
        else
          put(page, make(page))
        end
      end
      local new = tl.focusPatch(data)
      eq(new ~= nil, true)
      if new == data then
        eq(shown(new), shown(fn.focusData()), "moved, round " .. round)
      else
        local names = {}
        for _, r in ipairs(new.rows) do eq(names[r.name], nil, "a name twice"); names[r.name] = true end
        local fresh = fn.focusData()
        eq(shown(new), shown(fresh), "round " .. round)
        data = rnd(2) == 1 and new or fresh
      end
    end
  end)

  -- While one call reads page J, `what` happens and another call brings the index up to date.
  local function whileReading(what)
    put("J", { task("J", 0, "one", " "), task("J", 20, "two", " ") })
    fake.during = function()
      what()
      tl.indexed("task")
    end
  end
  local function start()
    keep()
    fake.pages["Projects/P"] = "---\ntags: project\n---\n"
    fake.tasks = { task("J", 0, "one", " "), task("J", 20, "tow", " "), task("K", 0, "old", " ", { links = { "Projects/P" } }), task("K", 20, "k", " ") }
    tl.focusLast = nil
    local data = tl.focusNow()
    eq(tl.storedOk, true)
    return data
  end

  test("a page indexed while Focus reads another is not lost", function()
    start()
    whileReading(function() put("K", { task("K", 0, "new", " "), task("K", 20, "k", " ") }) end)
    tl.focusNow()
    eq(fake.during, nil)
    eq(shown(tl.focusNow()), shown(fn.focusData()))
    eq(tl.focusNow().index.total, 4)
  end)

  test("nor is one that became, or was, a project", function()
    start()
    whileReading(function()
      fake.pages["Projects/P"] = "no project now\n"
      indexed("Projects/P")
    end)
    tl.focusNow()
    eq(shown(tl.focusNow()), shown(fn.focusData()))
    eq(next(tl.focusNow().used.projects), nil)
  end)

  test("nor while the whole list is made", function()
    start()
    whileReading(function()
      fake.pages["Projects/P"] = "no project now\n"
      indexed("Projects/P")
      put("K", { task("K", 0, "new", " ", { links = { "Projects/P" } }), task("K", 20, "k", " ") })
    end)
    tl.focusLast = nil
    tl.focusNow()
    eq(shown(tl.focusNow()), shown(fn.focusData()))
    eq(next(tl.focusNow().used.projects), nil)
  end)

  test("nor by the map of states", function()
    keep()
    fake.tasks = { task("Tasks/a", 0, "a", " "), task("Tasks/a", 9, "s", " ", { parent = "Tasks/a@0" }), task("Tasks/b", 0, "b", " ") }
    eq(tl.stateOf("Tasks/b"), " ")
    put("Tasks/a", { task("Tasks/a", 0, "a", "DOING") })
    fake.during = function() put("Tasks/b", { task("Tasks/b", 0, "b", "DOING") }) end
    tl.stateOf("Tasks/b")
    eq(fake.during, nil)
    eq({ tl.stateOf("Tasks/a"), tl.stateOf("Tasks/b") }, { "DOING", "DOING" })
  end)

  test("another tab hears of pages indexed and deleted", function()
    keep()
    fake.tasks = { task("Tasks/a", 0, "a", " "), task("Tasks/a", 9, "s", " ", { parent = "Tasks/a@0" }), task("Tasks/b", 0, "b", " ") }
    local was, said = tl.channel, {}
    tl.channel = { postMessage = function(m) table.insert(said, m) end }
    eq(tl.stateOf("Tasks/b"), " ")
    event.dispatch("file:deleted", "Tasks/b.md")
    indexed("Tasks/a")
    tl.channel = was
    eq(#said, 2)
    -- as the other tab: it knows nothing yet, and the index still has the page
    tl.gonePages, tl.known = {}, {}
    eq(#tl.findRows(), 3)
    for _, m in ipairs(said) do tl.heard(m) end
    eq(#tl.findRows(), 2)
    eq(tl.stateOf("Tasks/b"), nil)
    tl.heard("Tasks/b") -- written again
    eq(#tl.findRows(), 3)
  end)

  test("whether a page has a task, as it loads: its own entries, else the query", function()
    local function ask(page)
      tl.known, tl.taskPageSeen, tl.stateMap, fake.asked = {}, {}, nil, 0
      return fn.isTaskPage(page), fake.asked
    end
    fake.tasks = { task("Tasks/a", 0, "a", " "), task("Tasks/b", 0, "s", " ", { parent = "Tasks/b@9" }) }
    eq({ ask("Tasks/a") }, { true, 0 })
    eq({ ask("Tasks/c") }, { false, 1 })
    eq({ ask("Tasks/b") }, { false, 1 })
    fake.noStore = true
    eq({ ask("Tasks/a") }, { true, 1 })
    fake.noStore = nil
    local was = datastore.batchGet
    datastore.batchGet = function() error("no such call") end
    eq({ ask("Tasks/a") }, { true, 1 })
    datastore.batchGet = was
  end)

  test("a title that begins another comes first, in Focus and in Find task", function()
    fake.tasks = { task("N", 0, "call Sam back", " ", { due = D }), task("N", 40, "call Sam", " ", { due = D }) }
    local names = {}
    for _, r in ipairs(fn.focusData().rows) do if not r.isFolder then table.insert(names, r.label) end end
    eq(table.concat(names, ","), "call Sam,call Sam back")
    local found = tl.findRows()
    eq(found[1].name .. "," .. found[2].name, "call Sam,call Sam back")
  end)

  test("Find task: closed tasks by the day they were closed, else by their due date, the last first", function()
    fake.tasks = {
      task("N", 0, "none", "x"), task("N", 10, "due late", "x", { due = "2026-09-09" }),
      task("N", 20, "closed", "x", { completed = "2026-05-05", due = "2027-01-01" }), task("N", 30, "due early", "x", { due = "2026-01-01" }),
    }
    local names = {}
    for _, r in ipairs(tl.findRows()) do table.insert(names, r.name) end
    eq(table.concat(names, ","), "due late,closed,due early,none")
  end)

  test("no numbered escapes: Space Lua leaves \\1 as two characters", function()
    local file = io.open("throughline.lua")
    local source = file:read("*a")
    file:close()
    for line in source:gmatch("[^\n]+") do
      if not line:match("^%s*%-%-") and line:match('"[^"]*\\%d') then error(line) end
    end
  end)
end
