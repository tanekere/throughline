-- tl.deleteTaskPage(target) in the fake space: which lines go from the pages
-- that list the task (#5). A projection is a list item that starts with a
-- link to the page; it goes with its own line and nothing else.
return function(t)
  local tl, fake, eq, test = t.tl, t.fake, t.eq, t.test

  local function delete(target, page)
    fake.pages[target] = "- [ ] the task\n"
    fake.pages["Projects/P"] = page
    tl.deleteTaskPage(target)
    return fake.pages["Projects/P"]
  end

  test("the projection goes, the blank line above it stays", function()
    eq(delete("Tasks/a", "Some text\n\n- [[Tasks/a|a]]\n- [[Tasks/b|b]]\n"),
      "Some text\n\n- [[Tasks/b|b]]\n")
    eq(delete("Tasks/c", "Top\n\n\n- [[Tasks/c|c]]\n"), "Top\n\n\n")
  end)

  test("indented, numbered, quoted, first-line and last-line projections all go", function()
    eq(delete("Tasks/c",
      "- [[Tasks/c]]\n\nMiddle\n\n\n  - [[Tasks/c|c]]\n1. [[Tasks/c]]\n+ [[Tasks/c]]\n> - [[Tasks/c]]\n- [[Tasks/cx]] no\nkeep\n\n- [[Tasks/c|c]]"),
      "\nMiddle\n\n\n- [[Tasks/cx]] no\nkeep\n")
    eq(delete("Tasks/c", "- [[Tasks/c]]"), "")
  end)

  test("a link that is not at the start of a list item stays", function()
    eq(delete("Tasks/c", "See [[Tasks/c]] here\n- note on [[Tasks/c]]\n"),
      "See [[Tasks/c]] here\n- note on [[Tasks/c]]\n")
  end)

  test("pattern characters in the page name are matched literally", function()
    eq(delete("Tasks/a-b", "- [[Tasks/a-b]]\n- [[Tasks/ab]]\n- [[Tasks/b]]\n"),
      "- [[Tasks/ab]]\n- [[Tasks/b]]\n")
  end)

  test("the task page itself is deleted once the Undo is over", function()
    delete("Tasks/c", "- [[Tasks/c]]\n")
    eq(fake.deleted, {})
    eq(tl.deleting["Tasks/c"], true)
    tl.finishDelete("Tasks/c")
    eq(fake.deleted, { "Tasks/c" })
    eq(fake.pages["Tasks/c"], nil)
  end)

  test("Undo keeps the task page and puts the projection back", function()
    eq(delete("Tasks/c", "x\n\n- [[Tasks/c]]\n"), "x\n\n")
    tl.undoDelete("Tasks/c", { { page = "Projects/P", before = "x\n\n- [[Tasks/c]]\n", after = "x\n\n" } }, false)
    eq(fake.pages["Projects/P"], "x\n\n- [[Tasks/c]]\n")
    tl.finishDelete("Tasks/c")
    eq(fake.deleted, {})
    eq(fake.pages["Tasks/c"], "- [ ] the task\n")
  end)

  test("cancelling changes nothing", function()
    fake.confirm = false
    eq(delete("Tasks/c", "x\n\n- [[Tasks/c]]\n"), "x\n\n- [[Tasks/c]]\n")
    eq(fake.pages["Tasks/c"], "- [ ] the task\n")
  end)

  test("what else is on or under a projection's line stays, without the link", function()
    eq(delete("Tasks/c", "- [[Tasks/c|The task]] [[Projects/P]] [time: 2h30m]\n  drew the draft\n- [[Tasks/z]]\n- [[Tasks/c|C]]\n  - ask Ann\n"),
      "- The task [[Projects/P]] [time: 2h30m]\n  drew the draft\n- [[Tasks/z]]\n- C\n  - ask Ann\n")
    eq(string.find(fake.confirmed, "2 of these lines have more", 1, true) ~= nil, true, fake.confirmed)
  end)

  test("the timer of an undone delete leaves a later delete alone", function()
    delete("Tasks/c", "- [[Tasks/c]]\n")
    local first = fake.timers[#fake.timers].fn
    tl.undoLast()
    tl.deleteTaskPage("Tasks/c")
    first()
    eq(fake.deleted, {})
    eq(tl.deleting["Tasks/c"], true)
    tl.undoLast()
    eq(fake.pages["Projects/P"], "- [[Tasks/c]]\n")
  end)

  test("a page edited or listed again within its Undo time is kept", function()
    delete("Tasks/c", "- [[Tasks/c]]\n")
    fake.pages["Tasks/c"] = "- [ ] the task\nnew\n"
    fake.timers[#fake.timers].fn()
    eq(fake.deleted, {})
    eq(fake.notes[#fake.notes].msg, '"the task" kept: it changed since its delete')
    delete("Tasks/c", "- [[Tasks/c]]\n")
    fake.pages["Notes/n"] = "- [[Tasks/c]]\n"
    fake.timers[#fake.timers].fn()
    eq(fake.deleted, {})
  end)

  test("keeping subtasks: their own project stays, and the rest is named", function()
    fake.pages["Projects/Q"] = "q\n"
    fake.pages["Projects/P"] = "## Tasks\n\n- [[Tasks/c]]\n"
    fake.pages["Tasks/c"] = "- [ ] main [[Projects/P]]\n  - [ ] one\n\n  - [ ] two [[Projects/Q|q]]\n  - [ ] [due: 2027-01-01]\n\n- [ ] extra\n"
    fake.pick = "Delete it, and make its 3 subtask(s) tasks of their own"
    tl.deleteTaskPage("Tasks/c")
    eq(string.find(fake.confirmed, "Deleted with it: 1 other task(s) on the page.", 1, true) ~= nil, true, fake.confirmed)
    eq(string.find(fake.confirmed, "of their own, in P?\n\n• one\n• two q, in Q\n• ", 1, true) ~= nil, true, fake.confirmed)
    eq(fake.pages["Projects/P"], "## Tasks\n\n- [[Tasks/one|one]]\n- [[Tasks/task|task]]\n")
    eq(fake.pages["Projects/Q"], "q\n\n## Tasks\n\n- [[Tasks/two-q|two q]]\n")
    eq(string.find(fake.pages["Tasks/two-q"], "- [ ] two [[Projects/Q|q]]\n", 1, true) ~= nil, true)
  end)

  test("a projection whose title has brackets goes too", function()
    local P = "- [[Tasks/a]]\n- " .. tl.linkTo("Tasks/c", "x ]] y[0]") .. "\n- [[Tasks/z]]\n"
    eq(delete("Tasks/c", P), "- [[Tasks/a]]\n- [[Tasks/z]]\n")
    fake.timers[#fake.timers].fn()
    eq(fake.deleted, { "Tasks/c" })
    eq(delete("Tasks/c", "- [[Tasks/c|x[0] y]] [time: 1h]\n- [[Tasks/c|x]] [[Notes/n|n[0] m]]\n"), "- x[0] y [time: 1h]\n- x [[Notes/n|n[0] m]]\n")
    -- not a link: stays as it is
    eq(delete("Tasks/c", "- [[Tasks/c] x\n"), "- [[Tasks/c] x\n")
  end)
end
