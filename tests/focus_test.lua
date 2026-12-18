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
end
