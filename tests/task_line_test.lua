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
    eq(line("- item\n  - [ ] sub\n"), nil)
    eq(line("- item\n\n  - [ ] sub\n- [ ] top\n"), "- [ ] top")
    eq(line("1. item\n   - [ ] sub\n- [ ] top\n"), "- [ ] top")
  end)

  test("every form the index takes as a top-level task counts", function()
    eq(line("1. [ ] main\n\n- [ ] other\n"), "1. [ ] main")
    eq(line("+ [ ] main\n- [ ] other\n"), "+ [ ] main")
    eq(line("-  [ ] main\n"), "-  [ ] main")
    -- indented under plain text, not under a list item
    eq(line("Notes\n  - [ ] main\n- [ ] other\n"), "- [ ] main")
  end)

  test("code blocks and frontmatter hold no task", function()
    eq(line("```\n- [ ] sample\n```\n- [ ] real\n"), "- [ ] real")
    eq(line("~~~~\n~~~\n- [ ] sample\n~~~~\n- [ ] real\n"), "- [ ] real")
    eq(line("---\na:\n- [ ] x\n---\n- [ ] real\n"), "- [ ] real")
  end)

  test("a CRLF line end is not part of the line", function()
    eq(line("---\r\na: 1\r\n---\r\n- [ ] A\r\nnotes\r\n"), "- [ ] A")
  end)

  test("nil when there is no task", function()
    eq(line(""), nil)
    eq(line("just text\n- plain item\n"), nil)
  end)
end
