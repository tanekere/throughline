-- The projects overview's data: grouping by project, updates from the index,
-- and whether completed projects show.
return function(t)
  local fn, eq, test, fake = t.fn, t.eq, t.test, t.fake

  test("byLinkedPage groups by linked project, once per entry", function()
    local a = { links = { "Projects/A", "Projects/A", "Notes/x" } }
    local b = { links = { "Projects/B", "Projects/A" } }
    local c = { links = { "Notes/y" } }
    local d = {}
    local got = fn.byLinkedPage({ a, b, c, d }, { ["Projects/A"] = true, ["Projects/B"] = true })
    eq(#got["Projects/A"], 2)
    eq(got["Projects/A"][1] == a and got["Projects/A"][2] == b, true)
    eq(#got["Projects/B"], 1)
    eq(got["Notes/x"], nil)
  end)

  test("indexedUpdates: dated headings with a health, newest first, projects only", function()
    fake.headers = {
      { page = "Projects/A", name = "2026-10-10 ", health = "On track", level = 3 },
      { page = "Projects/A", name = "2026-10-17 ", health = "at_risk", level = 3 },
      { page = "Projects/A", name = "Updates", level = 2 },
      { page = "Projects/A", name = "Notes", health = "on-track", level = 3 },
      { page = "Journal/x", name = "2026-10-20 ", health = "off-track", level = 3 },
    }
    local got = fn.indexedUpdates({ ["Projects/A"] = true })
    eq(got, { ["Projects/A"] = {
      { date = "2026-10-17", health = "at-risk" },
      { date = "2026-10-10", health = "on-track" },
    } })
  end)

  test("showsClosed: a remembered choice wins over showCompleted", function()
    eq(fn.showsClosed(nil, true), true)
    eq(fn.showsClosed(nil, nil), false)
    eq(fn.showsClosed("0", true), false)
    eq(fn.showsClosed("1", nil), true)
    eq(fn.showsClosed("1", false), true)
  end)
end
