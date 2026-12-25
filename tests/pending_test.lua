-- What Throughline wrote moments ago wins over the index, but only while the
-- task page still says it.
return function(t)
  local tl, fake, eq, test = t.tl, t.fake, t.eq, t.test

  local function page(text)
    fake.pages["Tasks/a"] = text
    fake.tasks = { { tag = "task", page = "Tasks/a", ref = "Tasks/a@0", pos = 0, state = " ", name = "a", due = "2026-12-28" } }
  end
  local function shown()
    tl.stateMap = nil
    return { tl.sources(nil)[1].state, tl.stateOf("Tasks/a"), tl.dueOf("Tasks/a") }
  end

  test("a state and a due date just written show before the index has them", function()
    page("- [ ] a [due: 2026-12-28]\n")
    tl.setTaskPageState("Tasks/a", "DOING")
    tl.setTaskAttr("Tasks/a", "due", "2026-12-30")
    eq(shown(), { "DOING", "DOING", "2026-12-30" })
  end)

  test("put back on the page, they no longer do", function()
    page("- [ ] a [due: 2026-12-28]\n")
    tl.setTaskPageState("Tasks/a", "DOING")
    tl.setTaskAttr("Tasks/a", "due", "2026-12-30")
    page("- [ ] a [due: 2026-12-28]\n")
    eq(shown(), { " ", " ", "2026-12-28" })
    eq(tl.pending["Tasks/a"], nil)
    eq(tl.pendingDue["Tasks/a"], nil)
  end)

  test("one put back leaves the other", function()
    page("- [ ] a [due: 2026-12-28]\n")
    tl.setTaskPageState("Tasks/a", "DOING")
    tl.setTaskAttr("Tasks/a", "due", nil)
    fake.pages["Tasks/a"] = "- [ ] a\n"
    eq(tl.checkPending("Tasks/a"), true)
    eq(tl.pending["Tasks/a"], nil)
    eq(tl.pendingDue["Tasks/a"].due, false)
    eq(tl.checkPending("Tasks/a"), false, "nothing more to forget")
  end)

  test("state and due date of a page's task: the last due counts, a subtask's does not", function()
    eq({ tl.stateAndDue("x\n- [DOING] a [due: 2026-12-01] [due: \"2026-12-02\"]\n  - [ ] s [due: 2026-12-03]\n") }, { "DOING", "2026-12-02" })
    eq({ tl.stateAndDue("- [ ] a\n") }, { " ", false })
    eq({ tl.stateAndDue("no task\n") }, {})
  end)
end
