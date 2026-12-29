-- Find task and the find box of Focus (#26).
return function(t)
  local tl, fn, fake, eq, test = t.tl, t.fn, t.fake, t.eq, t.test
  local D = os.date("%Y-%m-%d")
  local function day(n) return fn.addDays(D, n) end
  local function task(page, pos, name, state, more)
    local o = { tag = "task", ref = page .. "@" .. pos, page = page, pos = pos, name = name, state = state, links = {} }
    for k, v in pairs(more or {}) do o[k] = v end
    return o
  end

  test("Find task lists every task, open ones first, closed ones last", function()
    fake.pages["Projects/P"] = "---\ntags: project\n---\n"
    fake.pages["Tasks/a"] = "- [ ] a\n"
    fake.tasks = {
      task("J", 0, "cancelled", "CANCELLED", { cancelled = day(-1) }),
      task("J", 20, "done long ago", "x", { completed = day(-9) }),
      task("J", 40, "done lately", "x", { completed = day(-2) }),
      task("J", 60, "some day", "BACKLOG"),
      task("J", 80, "no date", " "),
      task("Tasks/a", 0, "late", " ", { due = day(-1), links = { "Projects/P" } }),
      task("J", 100, "started", "DOING"),
      task("Library/X", 0, "a library's", " "),
    }
    local names, at = {}, {}
    for _, r in ipairs(tl.findRows()) do table.insert(names, r.name); at[r.name] = r end
    eq(names, { "started", "late", "no date", "some day", "done lately", "done long ago", "cancelled" })
    eq({ at["late"].at, at["late"].project, at["late"].open }, { "Tasks/a", "P", true })
    eq({ at["no date"].at, at["no date"].project }, { "J@80", "" })
    eq({ at["done lately"].closed, at["done lately"].open }, { true, false })
  end)

  test("a task with a $word is opened at its place, not at that word", function()
    fake.tasks = { task("J", 40, "anchored $myanc", " ", { ref = "myanc" }) }
    eq(tl.findRows()[1].at, "J@40")
    eq(fn.focusData().rows[2].ref, "J@40")
  end)

  test("the rows hold until a task they are made from changes", function()
    fake.pages["P"] = "notes\n"
    local function index(more)
      fake.tasks = { task("J", 0, "one", " ", { due = D, text = "one" }), task("J", 20, "two", "DOING", more), task("K", 0, "three", " ") }
    end
    index()
    local data = fn.focusData()
    eq(tl.focusFresh(data), true)
    -- typing above the tasks moves them
    index()
    fake.tasks[1].pos, fake.tasks[2].pos = 7, 27
    tl.focusChanged["J"] = true
    eq(tl.focusFresh(data), true)
    local at = {}
    for _, r in ipairs(data.rows) do if r.label then at[r.label] = r.ref end end
    eq({ at.one, at.two }, { "J@7", "J@27" })
    -- where a row's task is now, also when the rows were not looked at since
    fake.tasks[2].pos = 40
    for _, r in ipairs(data.rows) do if r.label == "two" then eq(tl.placeNow(r, data.tasks["J"]), "J@40") end end
    -- the page is deleted, and the index still has its tasks
    tl.gonePages["J"] = true
    eq(#fn.focusData().rows, 2)
    tl.gonePages["J"], tl.focusChanged = nil, data.pages
    for _, more in ipairs({ { state = " " }, { due = D }, { name = "2" }, { tags = { "home" } }, { links = { "P" } }, { ["repeat"] = "weekly" } }) do
      index(more)
      eq(tl.focusFresh(data), false)
    end
    index()
    table.remove(fake.tasks, 1)
    eq(tl.focusFresh(data), false)
    index()
    eq(tl.focusFresh(data), true)
    -- a page that became a project
    tl.focusChanged["P"] = true
    eq(tl.focusFresh(data), true)
    fake.pages["P"] = "---\ntags: project\n---\n"
    eq(tl.focusFresh(data), false)
    fake.pages["P"] = "notes\n"
    tl.deleting["Tasks/a"] = true
    eq(tl.focusFresh(data), false)
    tl.deleting["Tasks/a"] = nil
    eq(tl.focusFresh(data), true)
    for i = 1, 6 do tl.focusChanged["page" .. i] = true end
    eq(tl.focusFresh(data), false)
    fn.focusData()
    eq(tl.focusFresh(data), false) -- not the last one
  end)

  test("the find box keeps the sections with a match, and counts those", function()
    fake.tasks = {
      task("J", 0, "Water the plants", " ", { due = day(-1) }),
      task("J", 20, "buy plants", "DOING"),
      task("J", 40, "call Sam", " "),
    }
    local data = fn.focusData()
    local function find(phrase)
      local names, f = {}, tl.findInFocus(data, phrase)
      for _, r in ipairs(f.rows) do table.insert(names, r.isFolder and "#" .. r.name or r.label) end
      return names, f.index.total
    end
    local names, n = find("PLANT")
    eq(names, { "#find:overdue", "Water the plants", "#find:doing", "buy plants" })
    eq(n, 2)
    names, n = find("plants water")
    eq({ #names, n }, { 2, 1 })
    names, n = find("(%")
    eq({ #names, n }, { 0, 0 })
    eq(data.rows[1].name, "overdue") -- the whole list is as it was
  end)
end
