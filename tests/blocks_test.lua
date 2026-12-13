-- blockAt(text, cursor): the task under the cursor with what is nested
-- below it, for Make task page. subtaskBlocks(text): the subtasks of a task
-- page's task, for Delete task page.
--
-- Positions here are byte offsets, as the text is ASCII. In SilverBullet `#`
-- counts UTF-16 units, the same units as editor positions.
return function(t)
  local fn, eq, test = t.fn, t.eq, t.test

  local text = table.concat({
    "# Website",
    "- [ ] Parent [[Projects/Website]]",
    "  - [ ] Child one",
    "    notes under child",
    "  - [ ] Child two",
    "",
    "after",
  }, "\n")
  -- 0-based offset of the first character of `s` in text
  local function at(s) return string.find(text, s, 1, true) - 1 end

  test("a nested task, with its notes and the project it inherits", function()
    local b = fn.blockAt(text, at("Child one") + 2)
    eq(b, {
      from = at("  - [ ] Child one"),
      to = at("notes under child") + #"notes under child",
      indent = "  ",
      lines = { "- [ ] Child one", "  notes under child" },
      nested = true,
      inheritedProject = "Projects/Website",
    })
  end)

  test("a top-level task takes everything indented below it", function()
    local b = fn.blockAt(text, at("- [ ] Parent"))
    eq(b.lines, {
      "- [ ] Parent [[Projects/Website]]",
      "  - [ ] Child one",
      "    notes under child",
      "  - [ ] Child two",
    })
    eq({ b.from, b.to, b.nested, b.inheritedProject },
      { at("- [ ] Parent"), at("Child two") + #"Child two", false, nil })
  end)

  test("the cursor at the very end of the task line still counts", function()
    eq(fn.blockAt(text, at("Child two") + #"Child two").lines, { "- [ ] Child two" })
  end)

  test("nil off a task line", function()
    eq(fn.blockAt(text, at("after")), nil)
    eq(fn.blockAt(text, at("notes under")), nil)
    eq(fn.blockAt("- [[Projects/X]] context", 3), nil)
    eq(fn.blockAt("- [ ]", 2), nil)
  end)

  test("a project link above counts only in the folder setting", function()
    t.fake.config["throughline.projectFolder"] = "Areas"
    eq(fn.blockAt(text, at("Child one")).inheritedProject, nil)
    eq(fn.blockAt("- [ ] P [[Areas/Home]]\n  - [ ] c", 26).inheritedProject, "Areas/Home")
  end)

  local page = table.concat({
    "---",
    "x: 1",
    "---",
    "- [ ] Main [[Projects/W]]",
    "  - [ ] First [due: 2026-12-01]",
    "    more about first",
    "    - [x] nested",
    "  - [DOING] Second [[People/Ann|Ann]]",
    "  plain note line",
    "  - [[Tasks/other]] projection",
    "Notes after",
    "  - [ ] not under the task",
  }, "\n")

  test("subtaskBlocks: each direct subtask with what is nested under it", function()
    local bs = fn.subtaskBlocks(page)
    eq(#bs, 2, "count")
    eq(bs[1], {
      title = "First",
      lines = { "- [ ] First [due: 2026-12-01]", "  more about first", "  - [x] nested" },
    })
    eq(bs[2], { title = "Second Ann", lines = { "- [DOING] Second [[People/Ann|Ann]]" } })
  end)

  test("subtaskBlocks: none without a task or without subtasks", function()
    eq(fn.subtaskBlocks("notes\n  - [ ] sub\n"), {})
    eq(fn.subtaskBlocks("- [ ] Alone\n\n  - [ ] after a blank line\n"), {})
  end)
end
