-- tl.setTaskAttr(page, key, value) against a page in the fake space: the
-- whole page text before and after.
return function(t)
  local tl, fake, eq, test = t.tl, t.fake, t.eq, t.test

  local function set(text, key, value)
    fake.pages["Tasks/a"] = text
    tl.setTaskAttr("Tasks/a", key, value)
    return fake.pages["Tasks/a"]
  end

  test("adds the attribute at the end of the task line only", function()
    eq(set("---\nx: 1\n---\n- [ ] Do it [[Projects/W]]\nnotes\n", "due", "2026-12-20"),
      "---\nx: 1\n---\n- [ ] Do it [[Projects/W]] [due: 2026-12-20]\nnotes\n")
  end)

  test("replaces the attribute where it is", function()
    eq(set("- [ ] Do it [due: 2026-12-01] [[Projects/W]]\n", "due", "2026-12-20"),
      "- [ ] Do it [due: 2026-12-20] [[Projects/W]]\n")
  end)

  test("an empty or nil value removes the attribute and its space", function()
    eq(set("- [ ] Do it [due: 2026-12-01] [[Projects/W]]\n", "due", nil),
      "- [ ] Do it [[Projects/W]]\n")
    eq(set("- [ ] Do it [due: 2026-12-01]\n", "due", ""), "- [ ] Do it\n")
  end)

  test("removing a missing attribute leaves the page alone", function()
    eq(set("- [ ] Do it\n", "due", nil), "- [ ] Do it\n")
  end)

  test("a link value is replaced and removed whole", function()
    eq(set("- [ ] Wait [blockedBy: [[Tasks/b|B]]] more\n", "blockedBy", "[[Tasks/c]]"),
      "- [ ] Wait [blockedBy: [[Tasks/c]]] more\n")
    eq(set("- [ ] Wait [blockedBy: [[Tasks/b|B]]] more\n", "blockedBy", nil),
      "- [ ] Wait more\n")
  end)

  test("subtasks keep their own attributes", function()
    eq(set("- [ ] A [due: 2026-12-01]\n  - [ ] sub [due: 2026-12-01]\n", "due", "2026-12-20"),
      "- [ ] A [due: 2026-12-20]\n  - [ ] sub [due: 2026-12-01]\n")
  end)

  test("a key that only starts with the name is another key", function()
    eq(set("- [ ] A [dueish: x]\n", "due", "2026-12-20"),
      "- [ ] A [dueish: x] [due: 2026-12-20]\n")
  end)

  test("a % in the value is written as is", function()
    eq(set("- [ ] A [progress: 10]\n", "progress", "50%"), "- [ ] A [progress: 50%]\n")
  end)

  test("a page without a task is left alone, and the caller hears why", function()
    eq(set("just notes\n", "due", "2026-12-20"), "just notes\n")
    local old, why = tl.setTaskAttr("Tasks/a", "due", "2026-12-20")
    eq(old, nil)
    eq(why, "No task found on Tasks/a")
  end)

  test("the value it had comes back, for an Undo: the text, a link whole, or false", function()
    fake.pages["Tasks/a"] = "- [ ] A [due:  2026-12-01 ] [blockedBy: [[Tasks/b|B]]]\n"
    eq(tl.setTaskAttr("Tasks/a", "due", "2026-12-20"), "2026-12-01")
    eq(tl.setTaskAttr("Tasks/a", "blockedBy", nil), "[[Tasks/b|B]]")
    eq(tl.setTaskAttr("Tasks/a", "progress", "40"), false)
    eq(fake.pages["Tasks/a"], "- [ ] A [due: 2026-12-20] [progress: 40]\n")
  end)

  test("an Undo writes only while the value is still the one it set", function()
    fake.pages["Tasks/a"] = "- [ ] A [due: 2026-12-20]\n"
    local old, why = tl.setTaskAttr("Tasks/a", "due", "2026-12-01", "2026-12-24")
    eq(old, nil)
    eq(type(why), "string")
    eq(tl.setTaskAttr("Tasks/a", "due", "2026-12-01", "2026-12-20"), "2026-12-20")
    eq(tl.setTaskAttr("Tasks/a", "due", nil, "2026-12-01"), "2026-12-01")
    eq(tl.setTaskAttr("Tasks/a", "due", "2026-12-05", false), false)
    eq(fake.pages["Tasks/a"], "- [ ] A [due: 2026-12-05]\n")
  end)

  test("a failed write: nil and why", function()
    fake.pages["Tasks/a"] = "- [ ] A\n"
    fake.failWrites = "Couldn't write file"
    local old, why = tl.setTaskAttr("Tasks/a", "due", "2026-12-20")
    eq(old, nil)
    eq(string.find(why, "Couldn't write file", 1, true) ~= nil, true)
  end)

  test("the open page is changed through the editor", function()
    fake.current = "Tasks/a"
    eq(set("- [ ] A\n", "due", "2026-12-20"), "- [ ] A [due: 2026-12-20]\n")
  end)
end
