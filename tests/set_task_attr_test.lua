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

  test("a value with brackets or quotes is replaced and removed whole", function()
    eq(set("- [ ] A [blockedBy: [[Tasks/b]], [[Tasks/c]]] [due: 2026-12-01]\n", "blockedBy", "[[Tasks/d]]"),
      "- [ ] A [blockedBy: [[Tasks/d]]] [due: 2026-12-01]\n")
    eq(set("- [ ] A [blockedBy: [\"[[Tasks/b]]\", \"[[Tasks/c]]\"]] [due: 2026-12-01]\n", "blockedBy", nil),
      "- [ ] A [due: 2026-12-01]\n")
    eq(set("- [ ] A [blockedBy: \"[[Tasks/b]]\"] tail\n", "blockedBy", "[[Tasks/d]]"),
      "- [ ] A [blockedBy: [[Tasks/d]]] tail\n")
    eq(set("- [ ] A [note: 5\" pipe] [due: 2026-12-01]\n", "due", nil), "- [ ] A [note: 5\" pipe]\n")
    eq(set("- [ ] A [w: \"a ] b\"] z\n", "w", nil), "- [ ] A z\n")
  end)

  test("inline code and link text are not attributes", function()
    eq(set("- [ ] write `[due: x]` docs\n", "due", "2026-12-20"), "- [ ] write `[due: x]` docs [due: 2026-12-20]\n")
    eq(set("- [ ] read [due: dates](http://x)\n", "due", "2026-12-20"),
      "- [ ] read [due: dates](http://x) [due: 2026-12-20]\n")
    eq(set("- [ ] see [[due: x]]\n", "due", nil), "- [ ] see [[due: x]]\n")
  end)

  test("written twice, the last one is replaced and the others go", function()
    eq(set("- [ ] A [due: 2026-12-01] b [due: 2026-12-02]\n", "due", "2026-12-20"), "- [ ] A b [due: 2026-12-20]\n")
    eq(set("- [ ] A [due: 2026-12-01] b [due: 2026-12-02]\n", "due", nil), "- [ ] A b\n")
  end)

  test("an attribute on a further line of the task is the task's", function()
    eq(set("- [ ] A long\n  wrapped [due: 2026-12-01]\n\nnotes\n", "due", "2026-12-20"),
      "- [ ] A long\n  wrapped [due: 2026-12-20]\n\nnotes\n")
    eq(set("- [ ] A\n  [due: 2026-12-01]\n  more\n", "due", nil), "- [ ] A\n  more\n")
    eq(set("- [ ] A\n  [due: 2026-12-01]\n\nnotes\n", "due", nil), "- [ ] A\n\nnotes\n")
  end)

  test("a new attribute goes after the last indented line of the task's text", function()
    local function add(text) return set(text, "due", "2026-12-20") end
    eq(add("- [ ] A\n  wrapped\n"), "- [ ] A\n  wrapped [due: 2026-12-20]\n")
    eq(add("- [ ] A  \n  wrapped\n  twice  \n\n  second paragraph\n"),
      "- [ ] A  \n  wrapped\n  twice   [due: 2026-12-20]\n\n  second paragraph\n")
    eq(add("1. [ ] A\n   wrapped\n2. [ ] B\n"), "1. [ ] A\n   wrapped [due: 2026-12-20]\n2. [ ] B\n")
    eq(add("- [ ] A\n  wrapped\n  - [ ] sub\n"), "- [ ] A\n  wrapped [due: 2026-12-20]\n  - [ ] sub\n")
    eq(add("- [ ] A\r\n  wrapped\r\n"), "- [ ] A\r\n  wrapped [due: 2026-12-20]\r\n")
    -- blocks right under the task are not its text
    for _, below in ipairs({ "  | a | b |\n  |---|---|\n", "  <!-- note -->\n", "  ```\n  x\n  ```\n",
      "  > quote\n", "  # head\n", "  ===\n", "note at the margin\n" }) do
      eq(add("- [ ] A\n" .. below), "- [ ] A [due: 2026-12-20]\n" .. below)
    end
  end)

  test("textEnd: nested tasks and quotes", function()
    local function last(text, at) return tl.textEnd(t.fn.splitLines(text), at) end
    eq(last("- [ ] p\n  - [ ] sub\n    wrapped\n  - [ ] next\n", 2), 3)
    eq(last("> - [ ] a\n>   wrapped\n> - [ ] b\n", 1), 2)
    eq(last("> - [ ] a\n> note\nnote\n", 1), 1)
  end)

  test("CRLF line ends stay, after the attribute", function()
    eq(set("- [ ] A\r\nnotes\r\n", "due", "2026-12-20"), "- [ ] A [due: 2026-12-20]\r\nnotes\r\n")
  end)

  test("taskAttrs: quotes off, first link of a value, last of two", function()
    fake.pages["Tasks/a"] = "- [ ] A [due: \"2026-12-01\"] [progress: 10] [progress: 40]\n  [blockedBy: [[Tasks/bob's thing|x]], [[Tasks/c]]]\n"
    eq(tl.taskAttrs("Tasks/a"), { due = "2026-12-01", progress = "40", blockedBy = "Tasks/bob's thing" })
    eq(t.fn.linkTarget("[[Tasks/bob's thing]]"), "Tasks/bob's thing")
  end)

  test("Undo puts the task back as it was, order and all", function()
    local card, states = tl.refreshCard, tl.refreshStates
    tl.refreshCard, tl.refreshStates = function() end, function() end
    local text = "- [ ] A [due: 2026-12-01] tail [due: 2026-12-02]\nnotes\n"
    fake.pages["Tasks/a"] = text
    local old, edit = tl.setTaskAttr("Tasks/a", "due", nil)
    eq(fake.pages["Tasks/a"], "- [ ] A tail\nnotes\n")
    eq(tl.undoAttr("Tasks/a", "due", old, false, edit), true)
    eq(fake.pages["Tasks/a"], text)
    -- edited since: only the value goes back
    old, edit = tl.setTaskAttr("Tasks/a", "due", "2026-12-20")
    fake.pages["Tasks/a"] = "- [x] A tail [due: 2026-12-20] more\nnotes\n"
    eq(tl.undoAttr("Tasks/a", "due", old, "2026-12-20", edit), true)
    eq(fake.pages["Tasks/a"], "- [x] A tail [due: 2026-12-02] more\nnotes\n")
    tl.refreshCard, tl.refreshStates = card, states
  end)

  test("comments, escapes and link aliases hold no attributes", function()
    fake.pages["Tasks/m"] = "- [ ] A [due: 2026-12-01] <!-- [due: 2026-12-09] -->\n"
    tl.setTaskAttr("Tasks/m", "due", "2026-12-20")
    eq(fake.pages["Tasks/m"], "- [ ] A [due: 2026-12-20] <!-- [due: 2026-12-09] -->\n")
    fake.pages["Tasks/m"] = "- [ ] A \\[due: x] [[P|a [due: y]]]\n"
    eq(tl.taskAttrs("Tasks/m"), {})
    eq(#t.fn.attrsIn("[[Page]] [due: 1] [blockedBy: [[Tasks/b|B]]] [x: 2]"), 3)
  end)
end
