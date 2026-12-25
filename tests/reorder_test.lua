-- tl.reorder: moving a projection in a project page's list, and what it
-- hands back so that an Undo can restore the page (#22).
return function(t)
  local tl, fake, eq, test = t.tl, t.fake, t.eq, t.test

  local LIST = "# W\n\n- [[Tasks/a|a]]\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n\nafter\n"
  local function move(text, ...)
    fake.pages["Projects/W"] = text
    local before, after = tl.reorder("Projects/W", ...)
    return fake.pages["Projects/W"], before, after
  end

  test("moving returns the page before and after", function()
    local now, before, after = move(LIST, "Tasks/a", "a", nil, "Tasks/c")
    eq(now, "# W\n\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n- [[Tasks/a|a]]\n\nafter\n")
    eq({ before, after }, { LIST, now })
    eq(move(LIST, "Tasks/c", "c", "Tasks/a"), "# W\n\n- [[Tasks/c|c]]\n- [[Tasks/a|a]]\n- [[Tasks/b|b]]\n\nafter\n")
  end)

  test("nothing to move, nothing returned", function()
    local now, before = move(LIST, "Tasks/a", "a")
    eq({ now, before }, { LIST, nil })
  end)

  test("a projection that was not listed yet is added", function()
    eq((move(LIST, "Tasks/d", "d", "Tasks/b")),
      "# W\n\n- [[Tasks/a|a]]\n- [[Tasks/d|d]]\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n\nafter\n")
  end)

  test("nested lines move along, and the indentation follows the neighbour", function()
    local F = "- [[Tasks/f1|F1]]\n  - note about F1\n- [[Tasks/f2|F2]]\n  - [[Tasks/f3|F3]]\n    - deep\n- [[Tasks/f4|F4]]\n"
    eq((move(F, "Tasks/f1", "F1", nil, "Tasks/f4")),
      "- [[Tasks/f2|F2]]\n  - [[Tasks/f3|F3]]\n    - deep\n- [[Tasks/f4|F4]]\n- [[Tasks/f1|F1]]\n  - note about F1\n")
    eq((move(F, "Tasks/f3", "F3", "Tasks/f1")),
      "- [[Tasks/f3|F3]]\n  - deep\n- [[Tasks/f1|F1]]\n  - note about F1\n- [[Tasks/f2|F2]]\n- [[Tasks/f4|F4]]\n")
  end)

  test("numbered lists and CRLF line ends", function()
    eq((move("1. [[Tasks/a|a]]\r\n2. [[Tasks/b|b]] [time: 1h]\r\n", "Tasks/b", "b", "Tasks/a")),
      "2. [[Tasks/b|b]] [time: 1h]\r\n1. [[Tasks/a|a]]\r\n")
  end)

  test("a card under a number does not take the next number along", function()
    eq((move("1. Now\n   - [[Tasks/a|a]]\n2. Later\n   - [[Tasks/b|b]]\n", "Tasks/a", "a", nil, "Tasks/b")),
      "1. Now\n2. Later\n   - [[Tasks/b|b]]\n   - [[Tasks/a|a]]\n")
  end)
end
