-- Changing a task's state (#22, #38): what is written, what the caller gets
-- back for an Undo, and when nothing is written. Whole page text before and
-- after.
return function(t)
  local tl, fake, eq, test = t.tl, t.fake, t.eq, t.test

  -- what a task that is finished gets (#17)
  local DONE = " [completed: " .. os.date("%Y-%m-%d") .. "]"
  local FM = "---\npageDecoration:\n  tree:\n    hide: true\n---\n"

  test("a task page's state changes and the old one comes back", function()
    fake.pages["Tasks/a"] = FM .. "- [ ] Do it [[Projects/W]] [due: 2026-12-01]\n  - [ ] sub\nnotes\n"
    eq(tl.setTaskPageState("Tasks/a", "DOING"), " ")
    eq(fake.pages["Tasks/a"], FM .. "- [DOING] Do it [[Projects/W]] [due: 2026-12-01]\n  - [ ] sub\nnotes\n")
  end)

  test("an Undo writes only while the task is still in the state it set", function()
    fake.pages["Tasks/a"] = "- [x] A\n"
    local old, why = tl.setTaskPageState("Tasks/a", " ", "DOING")
    eq(old, nil)
    eq(type(why), "string")
    eq(fake.pages["Tasks/a"], "- [x] A\n")
    eq(tl.setTaskPageState("Tasks/a", " ", "x"), "x")
    eq(fake.pages["Tasks/a"], "- [ ] A\n")
  end)

  test("the open page is changed through the editor", function()
    fake.current = "Tasks/a"
    fake.pages["Tasks/a"] = "intro\n\n- [ ] A\n"
    eq(tl.setTaskPageState("Tasks/a", "x"), " ")
    eq(fake.pages["Tasks/a"], "intro\n\n- [x] A" .. DONE .. "\n")
  end)

  test("no task, or a failed write: nil and why, and the page is unchanged", function()
    fake.pages["Tasks/a"] = "just notes\n- [link](x)\n"
    local old, why = tl.setTaskPageState("Tasks/a", "x")
    eq(old, nil)
    eq(why, "No task found on Tasks/a")
    eq(fake.pages["Tasks/a"], "just notes\n- [link](x)\n")
    fake.pages["Tasks/b"] = "- [ ] B\n"
    fake.failWrites = "Couldn't write file"
    old, why = tl.setTaskPageState("Tasks/b", "x")
    eq(old, nil)
    eq(string.find(why, "Couldn't write file", 1, true) ~= nil, true)
    eq(fake.pages["Tasks/b"], "- [ ] B\n")
  end)

  test("the same state writes nothing and still reports it", function()
    fake.pages["Tasks/a"] = "- [DOING] A\n"
    fake.failWrites = "no writes expected"
    eq(tl.setTaskPageState("Tasks/a", "DOING"), "DOING")
  end)

  test("a task on another page changes at its offset; the old state comes back", function()
    local text = "# Day\n\n- [ ] first\n  - [WAITING] nested one [due: 2026-12-01]\n- [ ] last\n"
    fake.pages["Journal/d"] = text
    local pos = string.find(text, "- [WAITING]", 1, true) - 1
    eq(tl.setTaskStateAt("Journal/d", pos, "nested one", "x"), "WAITING")
    eq(fake.pages["Journal/d"], "# Day\n\n- [ ] first\n  - [x] nested one [due: 2026-12-01]" .. DONE .. "\n- [ ] last\n")
  end)

  test("a stale offset finds the task by its text", function()
    fake.pages["Journal/d"] = "new line above\n- [ ] first\n- [ ] second task\n"
    eq(tl.setTaskStateAt("Journal/d", 12, "second task", "DOING"), " ")
    eq(fake.pages["Journal/d"], "new line above\n- [ ] first\n- [DOING] second task\n")
  end)

  test("a task that is gone writes nothing", function()
    fake.pages["Journal/d"] = "- [ ] other\n"
    local old, why = tl.setTaskStateAt("Journal/d", 0, "second task", "x")
    eq(old, nil)
    eq(type(why), "string")
    eq(fake.pages["Journal/d"], "- [ ] other\n")
  end)

  test("an Undo at an offset checks the state it set", function()
    fake.pages["Journal/d"] = "- [DOING] task\n"
    eq(tl.setTaskStateAt("Journal/d", 0, "task", " ", "x"), nil)
    eq(fake.pages["Journal/d"], "- [DOING] task\n")
    eq(tl.setTaskStateAt("Journal/d", 0, "task", " ", "DOING"), "DOING")
    eq(fake.pages["Journal/d"], "- [ ] task\n")
  end)

  test("a task with a $anchor, or indented, changes state", function()
    fake.pages["Tasks/a"] = "- [ ] A $anc [due: 2026-12-01]\n"
    eq(tl.setTaskPageState("Tasks/a", "DOING"), " ")
    eq(fake.pages["Tasks/a"], "- [DOING] A $anc [due: 2026-12-01]\n")
    fake.pages["Tasks/a"] = "Notes\n  - [ ] A\n"
    eq(tl.setTaskPageState("Tasks/a", "x"), " ")
    eq(fake.pages["Tasks/a"], "Notes\n  - [x] A" .. DONE .. "\n")
  end)

  test("a page with CRLF line ends changes in the right place", function()
    fake.pages["Tasks/a"] = "---\r\na: 1\r\n---\r\n- [ ] T [due: 2026-12-01]\r\n"
    eq(tl.setTaskPageState("Tasks/a", "DOING"), " ")
    eq(fake.pages["Tasks/a"], "---\r\na: 1\r\n---\r\n- [DOING] T [due: 2026-12-01]\r\n")
  end)

  test("a similar title is not the task; several equal ones are refused", function()
    local text = "new\n- [x] Weekly review of the garden budget for May\n- [x] Weekly review of the garden budget for June\n"
    fake.pages["J"] = text
    eq(tl.setTaskStateAt("J", 49, "Weekly review of the garden budget for June", " ", "x"), "x")
    eq(fake.pages["J"], (string.gsub(text, "%[x%]( Weekly review of the garden budget for June)", "[ ]%1")))
    fake.pages["J"] = "- [ ] call Bob back\n"
    eq(tl.setTaskStateAt("J", 3, "call Bob", "x"), nil)
    fake.pages["J"] = "new\n- [ ] water\n- [ ] water\n"
    eq(tl.setTaskStateAt("J", 0, "water", "x"), nil)
    fake.pages["J"] = "new\n- [ ] milk\n- [ ] [[Projects/W]]\n"
    eq(tl.setTaskStateAt("J", 4, "[[Projects/W]]", "x"), " ")
    eq(fake.pages["J"], "new\n- [ ] milk\n- [x] [[Projects/W]]" .. DONE .. "\n")
    eq(tl.setTaskStateAt("J", 4, "", "x"), nil)
  end)

  test("tags, wrapped lines and other list markers do not hide a task", function()
    fake.pages["J"] = "- [ ] call #work Bob zebra [due: 2026-12-25]\n- [ ] short yak\n  second half [due: 2026-12-25]\n1. [ ] num\n> - [ ] quoted\n"
    eq(tl.setTaskStateAt("J", 0, "call Bob zebra", "DOING"), " ")
    eq(tl.setTaskStateAt("J", 0, "short yak second half", "DOING"), " ")
    eq(tl.setTaskStateAt("J", 0, "num", "x"), " ")
    eq(tl.setTaskStateAt("J", 0, "quoted", "x"), " ")
    eq(fake.pages["J"], "- [DOING] call #work Bob zebra [due: 2026-12-25]\n- [DOING] short yak\n  second half [due: 2026-12-25]\n1. [x] num" .. DONE .. "\n> - [x] quoted" .. DONE .. "\n")
  end)

  test("at the index's position: tags by punctuation, odd line starts, quotes, inner items", function()
    local cases = {
      { "- [ ] Ring about form #work, today [due: 2026-12-25]\n", 0, "Ring about form , today" },
      { "- [ ] post letter #home.\n", 0, "post letter ." },
      { "- [ ] (#tag) paren\n", 0, "() paren" },
      { "- [ ] text#tag z\n", 0, "text z" },
      { "- [ ] a #<two words> end\n", 0, "a  end" },
      { "- [ ] issue #12 and C# too\n", 0, "issue #12 and C# too" },
      { "- - [ ] inner\n", 2, "inner" },
      { "- [ ] born in\n1986. in town\n", 0, "born in\n1986. in town" },
      { "- [ ] some\n***bold*** text\n", 0, "some\n***bold*** text" },
      { "> > - [ ] some\n> > wrapped\n", 4, "some\n> > wrapped" },
    }
    for _, c in ipairs(cases) do
      fake.pages["Notes/n"] = c[1]
      local old, why = tl.setTaskStateAt("Notes/n", c[2], c[3], "x")
      eq(old, " ", c[1] .. tostring(why))
      eq((string.gsub(fake.pages["Notes/n"], " %[completed: [%d-]+%]", "")), (string.gsub(c[1], "%[ %]", "[x]", 1)))
    end
  end)

  test("a position that now holds a similar task is not taken", function()
    for _, text in ipairs({ "- [ ] Buy milk and eggs\n", "- [ ] Buy\n\n- [ ] milk\n", "- [ ] Buy\n" }) do
      fake.pages["Notes/n"] = text
      eq((tl.setTaskStateAt("Notes/n", 0, "Buy milk", "x")), nil)
      eq(fake.pages["Notes/n"], text)
    end
  end)

  test("of tasks with the same text, a Focus row changes its own, wherever the lines went", function()
    local function index(...)
      local out = {}
      for i, pos in ipairs({ ... }) do
        out[i] = { page = "J", pos = pos, name = "call Bob", text = "call Bob" .. (i == 2 and " [due: 2026-12-01]" or ""), state = " " }
      end
      return out
    end
    local page = "- [ ] call Bob\n- [ ] call Bob [due: 2026-12-01]\n- [ ] call Bob\n"
    local function twins(nth) return tl.twinsOf(index(0, 15, 48), ({ 0, 15, 48 })[nth]) end
    -- the first now stands where the second was
    fake.pages["J"] = "- [ ] a line x\n" .. page
    local w = twins(2)
    eq(tl.setTaskStateAt("J", 15, "call Bob", "DOING", nil, nil, w), " ")
    eq(fake.pages["J"], "- [ ] a line x\n- [ ] call Bob\n- [DOING] call Bob [due: 2026-12-01]\n- [ ] call Bob\n")
    -- the Undo as well, after more lines
    fake.pages["J"] = "more\n" .. fake.pages["J"]
    eq(tl.setTaskStateAt("J", 15, "call Bob", " ", "DOING", nil, w.after), "DOING")
    eq(fake.pages["J"], "more\n- [ ] a line x\n" .. page)
    -- one more, one less, one changed or in another order: which is it?
    for _, text in ipairs({
      "- [ ] call Bob\n" .. page,
      "- [ ] call Bob\n- [ ] call Bob [due: 2026-12-01]\n",
      "- [ ] call Bob\n",
      (string.gsub(page, "2026%-12%-01", "2026-12-02")),
      "- [ ] call Bob [due: 2026-12-01]\n- [ ] call Bob\n- [ ] call Bob\n",
      "- [x] call Bob\n- [ ] call Bob [due: 2026-12-01]\n- [ ] call Bob\n",
    }) do
      fake.pages["J"] = text
      eq(tl.setTaskStateAt("J", 0, "call Bob", "x", nil, nil, twins(1)), nil)
      eq(fake.pages["J"], text)
    end
    -- one in a code block is none
    fake.pages["J"] = "```\n- [ ] call Bob\n```\n" .. page
    eq(tl.setTaskStateAt("J", 0, "call Bob", "DOING", nil, nil, twins(1)), " ")
    eq(fake.pages["J"], "```\n- [ ] call Bob\n```\n- [DOING] call Bob\n" .. string.sub(page, 16))
  end)
end
