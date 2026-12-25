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
      { page = "Projects/A", name = "2026-10-10 ", health = "On track", level = 3, pos = 80 },
      { page = "Projects/A", name = "2026-10-17 ", health = "at_risk", level = 3, pos = 40 },
      { page = "Projects/A", name = "Updates", level = 2 },
      { page = "Projects/A", name = "Notes", health = "on-track", level = 3 },
      { page = "Journal/x", name = "2026-10-20 ", health = "off-track", level = 3 },
    }
    local got = fn.indexedUpdates({ ["Projects/A"] = true })
    eq(got, { ["Projects/A"] = {
      { date = "2026-10-17", health = "at-risk", pos = 40 },
      { date = "2026-10-10", health = "on-track", pos = 80 },
    } })
  end)

  test("of two updates on one day the one higher on the page is the newer", function()
    fake.headers = {
      { page = "Projects/A", name = "2026-12-25", health = "on-track", pos = 90 },
      { page = "Projects/A", name = "2026-12-25", health = "off-track", pos = 10 },
    }
    eq(fn.indexedUpdates({ ["Projects/A"] = true })["Projects/A"][1].health, "off-track")
    local ups = t.tl.updatesOf("### 2026-12-25 [health: off-track]\nb\n\n### 2026-12-25 [health: on-track]\na\n")
    eq({ ups[1].health, ups[2].health }, { "off-track", "on-track" })
  end)

  test("showsClosed: a remembered choice wins over showCompleted", function()
    eq(fn.showsClosed(nil, true), true)
    eq(fn.showsClosed(nil, nil), false)
    eq(fn.showsClosed("0", true), false)
    eq(fn.showsClosed("1", nil), true)
    eq(fn.showsClosed("1", false), true)
  end)
end
