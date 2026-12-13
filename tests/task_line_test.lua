-- taskLineIn(text): where a task page's task line is, the first top-level
-- task on the page.
return function(t)
  local fn, eq, test = t.fn, t.eq, t.test

  local function line(text)
    local s, e = fn.taskLineIn(text)
    return s and string.sub(text, s, e) or nil
  end

  test("the first line, with or without a newline after it", function()
    eq({ fn.taskLineIn("- [ ] Do it\nnotes\n") }, { 1, 11 })
    eq({ fn.taskLineIn("* [x] done") }, { 1, 10 })
  end)

  test("a task line after frontmatter", function()
    local text = "---\na: b\n---\n- [DOING] X\n"
    eq({ fn.taskLineIn(text) }, { 14, 24 })
    eq(line(text), "- [DOING] X")
  end)

  test("an empty state counts", function()
    eq(line("intro\n- [] empty\n"), "- [] empty")
  end)

  -- #2: a list item that starts with a link is not a task
  test("a markdown link or a wiki link list item is skipped", function()
    eq(line("- [text](https://x.y)\n- [ ] real\n"), "- [ ] real")
    eq(line("- [[Projects/X]] context\n- [ ] real"), "- [ ] real")
  end)

  test("nested tasks are not the task line", function()
    eq(line("Notes\n  - [ ] sub\n"), nil)
    eq(line("Notes\n  - [ ] sub\n- [ ] top\n"), "- [ ] top")
  end)

  test("nil when there is no task", function()
    eq(line(""), nil)
    eq(line("just text\n- plain item\n"), nil)
  end)
end
