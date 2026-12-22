-- focusSection(task, now, horizon): which Focus section a task shows in.
-- Uses the default states: " " planned, BACKLOG, DOING active, WAITING held.
return function(t)
  local fn, eq, test = t.fn, t.eq, t.test
  local now, horizon = "2026-12-13", "2026-12-20"
  local function section(task) return fn.focusSection(task, now, horizon) end

  test("a past due date is overdue, whatever the state", function()
    eq(section({ state = " ", due = "2026-12-12" }), "overdue")
    eq(section({ state = "DOING", due = "2026-12-01" }), "overdue")
    eq(section({ state = "BACKLOG", due = "2026-11-30" }), "overdue")
    eq(section({ state = "WAITING", due = "2026-12-12", scheduled = "2026-12-20" }), "overdue")
  end)

  test("a past scheduled date alone is not overdue: Today, or Doing if active", function()
    eq(section({ state = " ", scheduled = "2026-12-01" }), "today")
    eq(section({ state = "BACKLOG", scheduled = "2026-12-12" }), "today")
    eq(section({ state = "WAITING", scheduled = "2026-12-12" }), "today")
    eq(section({ state = "DOING", scheduled = "2026-12-01" }), "doing")
    eq(section({ state = " ", due = "2026-12-20", scheduled = "2026-12-01" }), "today")
  end)

  test("active tasks are Doing before Today", function()
    eq(section({ state = "DOING" }), "doing")
    eq(section({ state = "DOING", due = "2026-12-13" }), "doing")
  end)

  test("due or scheduled today is Today, held or not", function()
    eq(section({ state = " ", due = "2026-12-13" }), "today")
    eq(section({ state = "WAITING", scheduled = "2026-12-13" }), "today")
  end)

  test("held tasks without a date today are On hold", function()
    eq(section({ state = "WAITING" }), "held")
    eq(section({ state = "BLOCKED", due = "2026-12-15" }), "held")
  end)

  test("Upcoming reaches the horizon, by the earlier date", function()
    eq(section({ state = " ", due = "2026-12-20" }), "upcoming")
    eq(section({ state = " ", due = "2026-12-21" }), "later")
    eq(section({ state = " ", due = "2026-12-30", scheduled = "2026-12-15" }), "upcoming")
    eq(section({ state = "BACKLOG", due = "2026-12-15" }), "upcoming")
  end)

  test("undated tasks are Backlog or Later", function()
    eq(section({ state = "BACKLOG" }), "backlog")
    eq(section({ state = " " }), "later")
    eq(section({ state = "SOMEDAY" }), "later")
  end)

  test("a configured state's category decides its section", function()
    t.fake.config["throughline.states"] = {
      { state = "REVIEW", category = "held" },
      { state = "NOW", category = "active" },
    }
    eq(section({ state = "REVIEW" }), "held")
    eq(section({ state = "NOW" }), "doing")
  end)

  -- Filtering: facetsOf names what a task can be found by, filterCounts and
  -- filterCss turn a filter into numbers and a style sheet.
  local ends = { week = "2026-12-20", month = "2027-01-12" }
  local function facets(task)
    local set = fn.facetsOf(task, now, ends, "Tasks/")
    local list = {}
    for f in pairs(set) do table.insert(list, f) end
    table.sort(list)
    return list
  end

  test("facetsOf: project, state, category, dates, tags and place", function()
    eq(facets({ page = "Tasks/a", state = "DOING", _project = "Projects/P", tags = { "x", "y z" },
      due = "2026-12-14", _date = "2026-12-14" }), {
      "project=Projects/P", "source=Tasks", "source=task-pages", "state=c:active", "state=s:DOING",
      "tag=x", "tag=y z", "when=month", "when=week" })
    eq(facets({ page = "index", state = " " }), {
      "project=none", "source=/", "source=other-pages", "state=c:planned", "state=s: ", "when=undated" })
  end)

  local function task(section, project, state, tag)
    local t2 = { page = "Journal/x", state = state, _project = project, tags = tag and { tag } or nil }
    return { section = section, facets = fn.facetsOf(t2, now, ends, "Tasks/") }
  end
  local index = fn.facetIndex({
    task("doing", "Projects/P", "DOING", "a"), task("doing", nil, "DOING"),
    task("later", "Projects/P", " "), task("held", "Projects/Q", "WAITING", "a"),
  })
  local function counts(f)
    local total, by = fn.filterCounts(index, f)
    return { total, by }
  end

  test("filterCounts: no filter, one, several, and one nothing matches", function()
    eq(counts({}), { 4, { doing = 2, later = 1, held = 1 } })
    eq(counts({ project = "" }), { 4, { doing = 2, later = 1, held = 1 } })
    eq(counts({ project = "Projects/P" }), { 2, { doing = 1, later = 1, held = 0 } })
    eq(counts({ project = "Projects/P", state = "c:active", tag = "a" }), { 1, { doing = 1, later = 0, held = 0 } })
    eq(counts({ project = "none" }), { 1, { doing = 1, later = 0, held = 0 } })
    eq(counts({ tag = "gone" }), { 0, { doing = 0, later = 0, held = 0 } })
  end)

  test("filterCss hides rows without every facet and sections with none left", function()
    local p, a = fn.facetClass("project=Projects/P"), fn.facetClass("tag=a")
    eq(p ~= a and fn.facetClass("project=Projects/P") == p, true)
    local css = fn.filterCss("#l", { project = "Projects/P", tag = "a" }, { doing = 1, held = 0 })
    eq(string.find(css, "#l .tl-task:not(." .. p .. "." .. a .. ") { display: none", 1, true) ~= nil, true)
    eq(string.find(css, "#l .sb-treeitem:has(> .tl-sec-held) { display: none", 1, true) ~= nil, true)
    eq(string.find(css, '.tl-sec-doing .sb-nav-primary::after { content: "1"; }', 1, true) ~= nil, true)
    eq(string.find(fn.filterCss("#l", {}, { doing = 2 }), ".tl-task:not", 1, true), nil)
  end)

  test("focusData gives every task a row of its own, also when tasks share a ref", function()
    -- SilverBullet's ref for a task with $PATH in it is "PATH", on any page
    local function sb(page, pos, ref, name, due)
      return { page = page, pos = pos, ref = ref, name = name, state = " ", due = due, tags = {} }
    end
    t.fake.tasks = {
      sb("Dup/A", 0, "PATH", "export $PATH alpha", "2020-01-01"),
      sb("Dup/B", 0, "PATH", "check $PATH beta", "2020-01-01"),
      sb("Dup/B", 40, "Dup/B@40", "plain", "2020-01-01"),
      -- a task page: its own task, and subtasks sharing the word
      sb("Tasks/x", 0, "PATH", "own $PATH", "2020-01-01"),
      sb("Tasks/x", 20, "PATH", "dated $PATH", "2020-01-01"),
      sb("Tasks/x", 50, "PATH", "undated $PATH"),
    }
    local names, seen = {}, 0
    local data = fn.focusData()
    for _, row in ipairs(data.rows) do
      if not row.isFolder then table.insert(names, row.name) end
    end
    table.sort(names)
    for _ in pairs(data.byName) do seen = seen + 1 end
    eq(names, { "overdue\tDup/A@0", "overdue\tDup/B@0", "overdue\tDup/B@40", "overdue\tTasks/x@20", "overdue\tp:Tasks/x" })
    eq(seen, #names)
    eq(data.index.total, #names)
    eq(data.byName["overdue\tp:Tasks/x"].label, "own $PATH")
  end)

  test("titleMarkdown: nil for a plain title, Markdown for one with markup", function()
    local function md(title)
      local m = fn.titleMarkdown(title)
      return m and (string.gsub(m.text, "\226\128\139", "|"))
    end
    -- plain titles stay labels, also when they start like a list or heading
    eq(md("call the bank, 1. first # x (now) & then"), nil)
    eq(md("**urgent** call"), "**urgent** call")
    eq(md("an _old_ *idea*"), "an _old_ *idea*")
    eq(md("see https://example.org/b soon"), "see https://example.org/b soon")
    -- "|" is the zero-width space that keeps a space out of what follows it
    eq(md("fix the `tl.sources` query"), "fix the |`tl.sources` query")
    eq(md("read [the docs](https://example.org/a) first"), "read |[the docs](https://example.org/a) first")
    eq(md("a ~~b~~ ==c=="), "a |~~b~~ |==c==")
    -- not markup: brackets without a link, a Lua expression, a line's start
    eq(md("a [b] [c][d] *e*"), "a \\[b\\] \\[c\\]\\[d\\] *e*")
    eq(md("${1+1} *x*"), "\\${1+1} *x*")
    eq(md("1. first *x*"), "1\\. first *x*")
    eq(md("# not a *heading*"), "\\# not a *heading*")
    eq(md("- a *dash*"), "\\- a *dash*")
    -- nothing is escaped inside code
    eq(md("use `t[1]` and `${x}` [y]"), "use |`t[1]` and |`${x}` \\[y\\]")
    eq(md("unclosed `tick [z]"), "unclosed \\`tick \\[z\\]")
    -- HTML shows as written, outside code, in a link's label and at the start
    eq(md("<table> overflows"), "\\<table> overflows")
    eq(md("fix <b>x</b> `<i>`"), "fix \\<b>x\\</b> |`<i>`")
    eq(md("a < b <!-- c -->"), "a \\< b \\<!-- c -->")
    eq(md("[a <b>](u) <https://e.org/a> <javascript:x>"), "[a \\<b>](u) |<https://e.org/a> \\<javascript:x>")
    eq(md("``a `<b>` c`` <i>"), "``a `<b>` c`` \\<i>")
    eq(md("\\`<b>\\` *x*"), "\\`\\<b>\\` *x*")
    -- brackets before what is no link, and an empty label
    eq(md("[Bob](mobile"), "\\[Bob\\](mobile")
    eq(md("[Bob](see the note)"), "\\[Bob\\](see the note)")
    eq(md("[a](u \"t\") [a [b] c](u)"), "[a](u \"t\") |[a \\[b\\] c](u)")
    eq(md("[a](u 't') [a](u (t))"), "[a](u 't') |[a](u (t))")
    eq(md("![](u.png) ![pic](u.png)"), "!\\[\\](u.png) ![pic](u.png)")
    -- what is already escaped stays that way
    eq(md("\\${1+1} \\<b> \\[x] \\"), "\\${1+1} \\<b> \\[x\\] \\")
    -- a rule, a code block or a quote would leave the row blank
    eq(md("***"), "\\***")
    eq(md("```js"), "\\`\\`\\`js")
    eq(md("~~~ *x*"), "\\~~~ *x*")
    eq(md(">*x*"), "\\>*x*")
  end)

  test("a filter survives being stored as text", function()
    local f = { project = "Projects/a = b", state = "s: ", when = "week" }
    eq(fn.decodeFilter(fn.encodeFilter(f)), f)
    eq(fn.decodeFilter(fn.encodeFilter({})), {})
    eq(fn.decodeFilter(nil), {})
  end)
end
