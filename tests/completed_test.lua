-- The date a task is finished or cancelled (#17): written and taken out with the
-- state, given back by an Undo, and what the board and the overview make of it.
return function(t)
  local tl, fn, fake, eq, test = t.tl, t.fn, t.fake, t.eq, t.test
  local D = os.date("%Y-%m-%d")
  local DONE, GONE = " [completed: " .. D .. "]", " [cancelled: " .. D .. "]"

  -- close, take back with the Undo, and close and reopen by hand: the text is the same
  test("closing adds one attribute, and Undo or opening again leaves the text as it was", function()
    for _, text in ipairs({
      "- [ ] A\n", "- [DOING] A [due: 2026-12-01]  \n", "- [ ] \n", "- [ ] two  spaces #tag $anc\n\nnotes  \n\n",
      "---\na: 1\n---\n- [ ] A\n  goes on\n  - [ ] sub [completed: 2026-01-01]\n\n- [ ] other", "- [ ] A\r\n  more\r\nx\r\n",
      "- [ ] A `[completed: x]` [link](u)\n- [x] B [completed: 2026-01-01]\n",
    }) do
      fake.pages["Tasks/a"] = text
      local old, edit = tl.setTaskPageState("Tasks/a", "x")
      eq((string.gsub(fake.pages["Tasks/a"], "%[completed: " .. string.gsub(D, "%-", "%%-") .. "%]", "", 1)) ~= text, true)
      local closed = fake.pages["Tasks/a"]
      eq(#closed, #text - #old + 1 + #DONE, text)
      eq(tl.setTaskPageState("Tasks/a", old, "x", edit), "x")
      eq(fake.pages["Tasks/a"], text)
      fake.pages["Tasks/a"] = closed
      tl.setTaskPageState("Tasks/a", old)
      eq(fake.pages["Tasks/a"], text)
    end
  end)

  test("the date goes after a wrapped task's last line, in a quote too", function()
    fake.pages["Tasks/a"] = "- [ ] A\n  goes on\n  - [ ] sub\n"
    tl.setTaskPageState("Tasks/a", "x")
    eq(fake.pages["Tasks/a"], "- [x] A\n  goes on" .. DONE .. "\n  - [ ] sub\n")
    fake.pages["J"] = "> - [ ] A\n>   goes on\n> - [ ] B\n"
    local _, edit = tl.setTaskStateAt("J", 2, "A goes on", "x")
    eq(fake.pages["J"], "> - [x] A\n>   goes on" .. DONE .. "\n> - [ ] B\n")
    tl.setTaskStateAt("J", 2, "A goes on", " ", "x", edit)
    eq(fake.pages["J"], "> - [ ] A\n>   goes on\n> - [ ] B\n")
  end)

  test("done and cancelled swap; within a category the date stays", function()
    fake.pages["Tasks/a"] = "- [x] A [completed: 2026-01-02] [due: 2026-01-01]\n"
    local _, edit = tl.setTaskPageState("Tasks/a", "CANCELLED")
    eq(fake.pages["Tasks/a"], "- [CANCELLED] A [due: 2026-01-01]" .. GONE .. "\n")
    tl.setTaskPageState("Tasks/a", "x", "CANCELLED", edit)
    eq(fake.pages["Tasks/a"], "- [x] A [completed: 2026-01-02] [due: 2026-01-01]\n")
    tl.setTaskPageState("Tasks/a", "X")
    eq(fake.pages["Tasks/a"], "- [X] A [completed: 2026-01-02] [due: 2026-01-01]\n")
  end)

  test("an Undo after another edit gives back the old date, not today's", function()
    fake.pages["Tasks/a"] = "- [x] A [completed: 2026-01-02]\n"
    local _, edit = tl.setTaskPageState("Tasks/a", " ")
    fake.pages["Tasks/a"] = "- [ ] A, more text\n"
    eq(tl.setTaskPageState("Tasks/a", "x", " ", edit), " ")
    eq(fake.pages["Tasks/a"], "- [x] A, more text [completed: 2026-01-02]\n")
    -- one closed by hand had none
    fake.pages["Tasks/a"] = "- [x] A\n"
    _, edit = tl.setTaskPageState("Tasks/a", " ")
    fake.pages["Tasks/a"] = "- [ ] B\n"
    tl.setTaskPageState("Tasks/a", "x", " ", edit)
    eq(fake.pages["Tasks/a"], "- [x] B\n")
  end)

  test("a done: date written by hand is enough", function()
    fake.pages["Tasks/a"] = "- [ ] A [done: 2026-12-01]\n"
    tl.setTaskPageState("Tasks/a", "x")
    eq(fake.pages["Tasks/a"], "- [x] A [done: 2026-12-01]\n")
  end)

  test("which day a task was closed on, and its chip", function()
    eq(tl.closedOn({ state = "x", done = true, completed = "2026-12-28" }), "2026-12-28")
    eq(tl.closedOn({ state = " ", done = "2026-12-01" }), "2026-12-01")
    eq(tl.closedOn({ state = "x", done = true }), nil)
    eq(tl.closedOn({ state = "CANCELLED", completed = "2026-12-28" }), nil)
    eq(tl.closedChip({ state = "x", completed = "2026-12-28" }).text, "Done Dec 28")
    eq(tl.closedChip({ state = "CANCELLED", cancelled = "2026-12-28" }).text, "Cancelled Dec 28")
    eq(tl.closedChip({ state = " ", completed = "2026-12-28" }), nil)
    local odd = tl.cleanAttrs({ state = "x", completed = "2026-14-28", text = "A [completed: 2026-14-28]" })
    eq(odd.completed, nil)
    eq(string.find(tl.closedChip(odd).cssClass, "tl-odd", 1, true) ~= nil, true)
  end)

  test("the overview counts what was done this week and in four weeks", function()
    fake.pages["Projects/P"] = "---\ntags: project\n---\n"
    local function task(n, state, more)
      local o = { tag = "task", ref = "Tasks/" .. n .. "@0", page = "Tasks/" .. n, pos = 0, name = n, state = state, links = { "Projects/P" } }
      for k, v in pairs(more) do o[k] = v end
      return o
    end
    -- 2026-12-25 is a Friday
    fake.tasks = { task("a", "x", { completed = "2026-12-21" }), task("b", "x", { completed = "2026-12-20" }),
      task("c", " ", { done = "2026-12-25" }), task("d", "CANCELLED", { cancelled = "2026-12-24" }),
      task("e", "x", { completed = "2026-11-27" }), task("f", "x", { completed = "2027-01-01" }), task("g", "x", {}) }
    local d = fn.projectData("2026-12-25")[1]
    eq({ d.doneWeek, d.doneMonth }, { 2, 3 })
  end)

  test("what is written by hand in completed or cancelled stays", function()
    local D = os.date("%Y-%m-%d")
    local function to(text, state, want)
      fake.pages["Tasks/a"] = text
      tl.setTaskPageState("Tasks/a", state)
      eq(fake.pages["Tasks/a"], want)
    end
    to("- [CANCELLED] A [cancelled: too dear]\n", " ", "- [ ] A [cancelled: too dear]\n")
    to("- [ ] A [cancelled: too dear]\n", "CANCELLED", "- [CANCELLED] A [cancelled: too dear]\n")
    to("- [CANCELLED] A [cancelled: too dear]\n", "x", "- [x] A [cancelled: too dear] [completed: " .. D .. "]\n")
    to("- [x] A [completed: 2026-12-01 by Sam]\n", " ", "- [ ] A [completed: 2026-12-01 by Sam]\n")
    to("- [x] A [completed: 2026-12-01]\n", "CANCELLED", "- [CANCELLED] A [cancelled: " .. D .. "]\n")
  end)
end
