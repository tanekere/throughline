-- tl.reorder: moving a projection in a project page's list, and what it
-- hands back so that an Undo can move it back (#22).
return function(t)
  local tl, fake, eq, test = t.tl, t.fake, t.eq, t.test

  local LIST = "# W\n\n- [[Tasks/a|a]]\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n\nafter\n"

  test("moving returns the neighbours it had, and moving back restores the page", function()
    fake.pages["Projects/W"] = LIST
    local before, after = tl.reorder("Projects/W", "Tasks/a", "a", nil, "Tasks/c")
    eq({ before, after }, { "Tasks/b", false })
    eq(fake.pages["Projects/W"], "# W\n\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n- [[Tasks/a|a]]\n\nafter\n")
    tl.reorder("Projects/W", "Tasks/a", "a", before, after)
    eq(fake.pages["Projects/W"], LIST)
  end)

  test("the last item comes back after its old neighbour", function()
    fake.pages["Projects/W"] = LIST
    local before, after = tl.reorder("Projects/W", "Tasks/c", "c", "Tasks/a")
    eq({ before, after }, { false, "Tasks/b" })
    tl.reorder("Projects/W", "Tasks/c", "c", before, after)
    eq(fake.pages["Projects/W"], LIST)
  end)

  test("a projection that was not listed yet returns nothing to undo", function()
    fake.pages["Projects/W"] = LIST
    eq(tl.reorder("Projects/W", "Tasks/d", "d", "Tasks/b"), nil)
    eq(fake.pages["Projects/W"], "# W\n\n- [[Tasks/a|a]]\n- [[Tasks/d|d]]\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n\nafter\n")
  end)
end
