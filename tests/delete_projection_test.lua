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

  test("indented, starred, first-line and last-line projections all go", function()
    eq(delete("Tasks/c",
      "- [[Tasks/c]]\n\nMiddle\n\n\n  - [[Tasks/c|c]]\n\t* [[Tasks/c]] tail\n- [[Tasks/cx]] no\nkeep\n\n- [[Tasks/c|c]]"),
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
end
