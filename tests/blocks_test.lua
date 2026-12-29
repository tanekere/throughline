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
      mark = "  - ",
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
    "",
    "Notes after",
    "  - [ ] not under the task",
  }, "\n")

  test("subtaskBlocks: each direct subtask with what is nested under it", function()
    local bs = fn.subtaskBlocks(page)
    eq(#bs, 2, "count")
    eq(bs[1], {
      title = "First more about first",
      lines = { "- [ ] First [due: 2026-12-01]", "  more about first", "  - [x] nested" },
    })
    eq(bs[2], { title = "Second Ann", lines = { "- [DOING] Second [[People/Ann|Ann]]", "plain note line" } })
  end)

  test("subtaskBlocks: none without a task or without subtasks", function()
    eq(fn.subtaskBlocks("notes\n  - [ ] sub\n"), {})
    eq(fn.subtaskBlocks("- [ ] Alone\n\n- [ ] another\n"), {})
  end)

  test("subtaskBlocks: blank lines, other list markers and CRLF do not end it", function()
    local bs, other = fn.subtaskBlocks("- [ ] P\r\n  - [ ] one\r\n\r\n  + [ ] two\r\n    1. [x] deep\r\n  1. [DOING] three\r\n\r\n## Notes\r\n\r\n- [ ] other\r\n")
    eq(bs, {
      { title = "one", lines = { "- [ ] one" } },
      { title = "two", lines = { "- [ ] two", "  1. [x] deep" } },
      { title = "three", lines = { "- [DOING] three" } },
    })
    eq(other, { notes = true, tasks = 1 })
  end)

  test("blockAt: nested text after a blank line, tabs, and other markers", function()
    local b = fn.blockAt("- [ ] A\n\n  - [ ] sub\n\n  para\n\nafter\n", 2)
    eq(b.lines, { "- [ ] A", "", "  - [ ] sub", "", "  para" })
    b = fn.blockAt("- [ ] top\n\t- [ ] A\n\t\t- [ ] deeper\n\t- [ ] sibling\n", 12)
    eq({ b.mark, b.lines }, { "\t- ", { "- [ ] A", "\t- [ ] deeper" } })
    b = fn.blockAt("  - [ ] A\n\t- [ ] child\n", 3)
    eq(b.lines, { "- [ ] A", "  - [ ] child" })
    b = fn.blockAt("1. [DOING] A\n2. [ ] B\n", 3)
    eq({ b.mark, b.lines }, { "1. ", { "- [DOING] A" } })
  end)

  local function append(text, item)
    local ls = {}
    for l in string.gmatch(text, "([^\n]*)\n") do table.insert(ls, l) end
    fn.appendToList(ls, item)
    return table.concat(ls, "\n") .. "\n"
  end

  test("appendToList: after what is nested under the last projection", function()
    eq(append("- [[Tasks/a|a]]\n  - a note\n\nend\n", "- [[Tasks/b|b]]"), "- [[Tasks/a|a]]\n  - a note\n- [[Tasks/b|b]]\n\nend\n")
    eq(append("- [[Tasks/a|a]]\n  - [[Tasks/c|c]]\n    - deep\n", "- [[Tasks/b|b]]"),
      "- [[Tasks/a|a]]\n  - [[Tasks/c|c]]\n    - deep\n- [[Tasks/b|b]]\n")
  end)

  test("appendToList: the Tasks heading wins, and an empty one is used", function()
    eq(append("## Tasks\n\n- [[Tasks/a|a]]\n\n## Log\n\n- [[Tasks/a|a]] slipped\n", "- [[Tasks/b|b]]"),
      "## Tasks\n\n- [[Tasks/a|a]]\n- [[Tasks/b|b]]\n\n## Log\n\n- [[Tasks/a|a]] slipped\n")
    eq(append("## Tasks\n\n## Updates\n", "- [[Tasks/b|b]]"), "## Tasks\n\n- [[Tasks/b|b]]\n\n## Updates\n")
    eq(append("## Tasks\nintro\n## Updates\n", "- [[Tasks/b|b]]"), "## Tasks\nintro\n\n- [[Tasks/b|b]]\n\n## Updates\n")
    eq(append("text\n", "- [[Tasks/b|b]]"), "text\n\n## Tasks\n\n- [[Tasks/b|b]]\n")
  end)

  test("a bullet between two numbers ends at the next number", function()
    local text = "1. Groceries\n   - [ ] milk\n2. Garage\n   - [ ] oil\n"
    local b = fn.blockAt(text, 18)
    eq(b.lines, { "- [ ] milk" })
    eq(string.sub(text, b.from + 1, b.to), "   - [ ] milk")
    b = fn.blockAt("- a\n  1. b\n     - [ ] c\n  2. d\n", 18)
    eq(b.lines, { "- [ ] c" })
    -- with no number around it, "1986. " goes on the text
    eq(fn.blockAt("- [ ] born in\n1986. in town\n", 3).lines, { "- [ ] born in", "1986. in town" })
    eq(fn.blockAt("1. a\n\ntext\n  - [ ] born in\n1986. in town\n", 16).lines[2], "1986. in town")
    eq(fn.subtaskBlocks("1. [ ] main\n   - [ ] one\n   2. [ ] two\n")[2].title, "two")
  end)

  test("taskEndIn: the same, whatever the line ends", function()
    for _, eol in ipairs({ "\n", "\r\n" }) do
      local text = "1. [ ] G" .. eol .. "   - [ ] alpha" .. eol .. "on" .. eol .. "2. [ ] Other [due: 1]" .. eol
      local s = string.find(text, "- [ ] alpha", 1, true)
      local e = fn.taskEndIn(text, s, s + 10)
      eq(string.sub(text, s, e), "- [ ] alpha" .. eol .. "on")
    end
  end)

  -- a line at the margin right after a subtask's text is that subtask's, as for SilverBullet
  local function kept(text)
    local bs, other, words = fn.subtaskBlocks(text)
    local out = {}
    for i, b in ipairs(bs) do out[i] = table.concat(b.lines, "|") end
    return out, other, words
  end

  test("subtaskBlocks: a line that a subtask's text goes on over is kept, and so is what follows", function()
    for _, eol in ipairs({ "\n", "\r\n" }) do
      local out, other, words = kept((string.gsub(
        "- [ ] g\n  - [ ] a\nlazy [[P]]\nmore\n  - [ ] b\n    - [ ] deep\nlazy\n\n  - [ ] c\n1986. x\n", "\n", eol)))
      eq(out, { "- [ ] a|lazy [[P]]|more", "- [ ] b|  - [ ] deep|lazy", "- [ ] c|1986. x" })
      eq(other, { notes = false, tasks = 0 })
      eq(words, { "  - [ ] a\nlazy [[P]]\nmore", "  - [ ] b", "  - [ ] c\n1986. x" })
    end
    -- after a paragraph, a quote or a table in the subtask
    for _, l in ipairs({ "\n    para", "    > quote", "    | x | y |\n    |---|---|" }) do
      eq(#kept("- [ ] g\n  - [ ] a\n" .. l .. "\nlazy\n  - [ ] b\n"), 2, l)
    end
  end)

  test("a | in the first line, as in a link with an alias: what follows is no table", function()
    eq(kept("- [ ] g\n  - [ ] a [[P|p]]\n| x | y |\n|---|---|\n  - [ ] b\n"), { "- [ ] a [[P|p]]|| x | y |||---|---|", "- [ ] b" })
    eq(kept("- [ ] g\n  - [ ] a \\| b\n| x | y |\n|---|---|\n"), { "- [ ] a \\| b" })
  end)

  test("needsBlank: only where the link would take what follows as its text", function()
    local function needs(text)
      local b, pg = fn.blockAt(text, (string.find(text, "[ ] k", 1, true))), t.tl.readPage(text)
      return t.tl.needsBlank(pg, t.tl.lineAt(text, b.from + 1), t.tl.lineAt(text, b.to + 1), b.mark .. "[[Tasks/k|k]]")
    end
    local T = "| x | y |\n|---|---|\n"
    for _, text in ipairs({ "- [ ] k\n" .. T, "- [ ] g\n  - [ ] k\n" .. T, "1. [ ] k\n" .. T, "- [ ] k\n    ## h\ntext\n",
      "- [ ] k\n\n      code\ntext\n", "- [ ] k\n  ```\n  x\n  ```\ntext\n", "- [ ] k\n  ## h\n2. x\n" }) do
      eq(needs(text), true, text)
    end
    for _, text in ipairs({ "- [ ] k", "- [ ] k\n", "- [ ] k\n\n" .. T, "- [ ] k\n- [ ] l\n", "- [ ] k\n## h\n", "- [ ] k\n<!-- c -->\n", "- [ ] k\n<div>x</div>\n",
      "- [ ] k\n---\n", "- [ ] k\n> q\n", "- [ ] k\n```\nx\n```\n", "1. [ ] k\n2. [ ] l\n", "- [ ] k\ntext\n", "- [ ] g\n  - [ ] k\n  - [ ] l\n" }) do
      eq(needs(text), false, text)
    end
  end)

  test("reading a page looks at its lines a fixed number of times", function()
    local find, n = string.find, 0
    local function count(k)
      local text = "- [ ] g\n" .. string.rep("  - [ ] a [[P]]\n    1. x\n    <!-- open\n", k)
      n = 0
      string.find = function(s, ...) n = n + #s; return find(s, ...) end
      fn.subtaskBlocks(text)
      string.find = find
      return n
    end
    local small = count(50)
    local big = count(400)
    eq(big < 16 * small, true, small .. " " .. big)
  end)

  test("subtaskBlocks, blockAt: what is no table stays none", function()
    local text = "- [ ] g\n  - [ ] a\nlazy\n  | x | y |\n  |---|---|\n  - [ ] b\n"
    eq(kept(text), { "- [ ] a|lazy|| x | y ||  |---|---|", "- [ ] b" })
    eq(fn.blockAt(text, 12).lines, { "- [ ] a", "lazy", "| x | y |", "  |---|---|" })
  end)

  test("subtaskBlocks: what starts a block at the margin ends the task", function()
    for _, l in ipairs({ "\nlazy", "## h", "#", "> q", "```\nx\n```", "~~~\nx\n~~~", "---", "***", "| x | y |\n|---|---|", "- x", "1. x",
      "-", "<div>x</div>", "<!-- c -->", "<!--\nx\n-->" }) do
      eq(kept("- [ ] g\n  - [ ] a\n" .. l .. "\n"), { "- [ ] a" }, l)
    end
    -- and no text goes on a heading or code
    for _, l in ipairs({ "    ## h", "    ```\n    x", "\n        code" }) do
      local out, other = kept("- [ ] g\n  - [ ] a\n" .. l .. "\nafter\n  - [ ] b\n")
      eq({ #out, other }, { 1, { notes = true, tasks = 1 } }, l)
    end
  end)

  test("subtaskBlocks: subtasks deeper than a heading or text before them, and numbered ones", function()
    eq(kept("- [ ] g\n\n  ## h\n    - [ ] a\n\n  text\n    - [ ] b\n"), { "- [ ] a||text", "- [ ] b" })
    eq(kept("- [ ] g\n\n  2. [ ] a\n  - note\n    - [ ] of the note\n  - [ ] b\n"), { "- [ ] a", "- [ ] b" })
  end)

  test("blockAt: with the lines a nested task goes on over, and no table", function()
    eq(fn.blockAt("- [ ] a\n  - [ ] b\nlazy\n  - [ ] c\n- [ ] d\n", 2).lines, { "- [ ] a", "  - [ ] b", "lazy", "  - [ ] c" })
    eq(fn.blockAt("- [ ] a\n  - [ ] b\nlazy\n  - [ ] c\n", 12).lines, { "- [ ] b", "lazy" })
    eq(fn.blockAt("- [ ] a\n| x | y |\n|---|---|\n", 2).lines, { "- [ ] a" })
    eq(fn.blockAt("- [ ] a\n| x | y |\n", 2).lines, { "- [ ] a", "| x | y |" })
  end)
end
