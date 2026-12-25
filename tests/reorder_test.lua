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

  local function cards(...)
    local out = {}
    for _, n in ipairs({ ... }) do table.insert(out, { page = "Tasks/" .. n, title = n }) end
    return out
  end

  test("a card dropped among cards that are not listed lists those above it first (E15)", function()
    eq((move(LIST, "Tasks/f", "f", "Tasks/e", "Tasks/d", cards("a", "b", "c", "d"))),
      "# W\n\n- [[Tasks/a|a]]\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n- [[Tasks/d|d]]\n- [[Tasks/f|f]]\n\nafter\n")
    -- a listed one, to the end of the column
    eq((move(LIST, "Tasks/a", "a", nil, "Tasks/e", cards("b", "d", "e"))),
      "# W\n\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n- [[Tasks/d|d]]\n- [[Tasks/e|e]]\n- [[Tasks/a|a]]\n\nafter\n")
    -- next to a listed one nothing else is listed
    eq((move(LIST, "Tasks/f", "f", "Tasks/d", "Tasks/c", cards("a", "b", "c"))),
      "# W\n\n- [[Tasks/a|a]]\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n- [[Tasks/f|f]]\n\nafter\n")
    -- the first card of a column without a listed one
    eq((move(LIST, "Tasks/f", "f", "Tasks/d", nil, {})),
      "# W\n\n- [[Tasks/a|a]]\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n- [[Tasks/f|f]]\n\nafter\n")
    -- no list yet
    eq((move("# W\n", "Tasks/f", "f", nil, "Tasks/d", cards("d"))), "# W\n\n## Tasks\n\n- [[Tasks/d|d]]\n- [[Tasks/f|f]]\n")
  end)

  local UPDATES = "\n## Updates\n### 2026-12-20 [health: on-track]\n- [[Tasks/u|u]] is done\n- [[Tasks/a]] goes on\n"

  test("a drag never moves the text of an update", function()
    local T = "## Tasks\n\n- [[Tasks/a|a]]\n- [[Tasks/b|b]]\n"
    eq((move(T .. UPDATES, "Tasks/u", "u", "Tasks/a")),
      "## Tasks\n\n- [[Tasks/u|u]]\n- [[Tasks/a|a]]\n- [[Tasks/b|b]]\n" .. UPDATES)
    -- next to a card that only an update names
    eq((move(T .. UPDATES, "Tasks/a", "a", nil, "Tasks/u", cards("b", "u"))),
      "## Tasks\n\n- [[Tasks/b|b]]\n- [[Tasks/u|u]]\n- [[Tasks/a|a]]\n" .. UPDATES)
    -- the updates first
    eq((move(string.sub(UPDATES, 2) .. "\n" .. T, "Tasks/a", "a", nil, "Tasks/b")),
      string.sub(UPDATES, 2) .. "\n## Tasks\n\n- [[Tasks/b|b]]\n- [[Tasks/a|a]]\n")
  end)

  test("updates inside the Tasks part, and dated ones without an Updates heading", function()
    local dated = "\n### 2026-12-20 [health: on-track]\n- [[Tasks/u|u]] is done\n"
    eq((move("# Tasks\n- [[Tasks/a|a]]\n" .. UPDATES, "Tasks/u", "u", "Tasks/a")),
      "# Tasks\n- [[Tasks/u|u]]\n- [[Tasks/a|a]]\n" .. UPDATES)
    eq((move("- [[Tasks/a|a]]\n" .. dated, "Tasks/u", "u")), "- [[Tasks/a|a]]\n- [[Tasks/u|u]]\n" .. dated)
    eq((move("# Tasks\ntext\n" .. UPDATES, "Tasks/u", "u")), "# Tasks\ntext\n\n- [[Tasks/u|u]]\n" .. UPDATES)
  end)

  test("a moved card takes its neighbour's kind of marker (S1 of T2)", function()
    local M = "1. [[Tasks/a|a]]\n2. [[Tasks/b|b]]\n   - note\n\ntext\n\n- [[Tasks/c|c]]\n  - note\n\n    more\n* [[Tasks/d|d]]\n"
    eq((move(M, "Tasks/b", "b", nil, "Tasks/d")),
      "1. [[Tasks/a|a]]\n\ntext\n\n- [[Tasks/c|c]]\n  - note\n\n    more\n* [[Tasks/d|d]]\n* [[Tasks/b|b]]\n   - note\n")
    eq((move(M, "Tasks/c", "c", nil, "Tasks/b")),
      "1. [[Tasks/a|a]]\n2. [[Tasks/b|b]]\n   - note\n3. [[Tasks/c|c]]\n   - note\n\n     more\n\ntext\n\n* [[Tasks/d|d]]\n")
    eq((move(M, "Tasks/d", "d", "Tasks/a")),
      "1. [[Tasks/d|d]]\n1. [[Tasks/a|a]]\n2. [[Tasks/b|b]]\n   - note\n\ntext\n\n- [[Tasks/c|c]]\n  - note\n\n    more\n")
    -- the same kind stays as it is, tabs too
    eq((move("- [[Tasks/a|a]]\n\t- n\n10) [[Tasks/b|b]]\n", "Tasks/a", "a", nil, "Tasks/b")),
      "10) [[Tasks/b|b]]\n11) [[Tasks/a|a]]\n\t- n\n")
    eq((move("- [[Tasks/a|a]]\n* [[Tasks/b|b]]\n", "Tasks/a", "a", nil, "Tasks/b")), "* [[Tasks/b|b]]\n- [[Tasks/a|a]]\n")
  end)

  test("a card added to the end of a list takes its kind of marker", function()
    eq((move("1. [[Tasks/a|a]]\n2. [[Tasks/b|b]]\n", "Tasks/c", "c")), "1. [[Tasks/a|a]]\n2. [[Tasks/b|b]]\n3. [[Tasks/c|c]]\n")
    eq((move("1. Now\n   - [[Tasks/a|a]]\n", "Tasks/c", "c")), "1. Now\n   - [[Tasks/a|a]]\n- [[Tasks/c|c]]\n")
  end)
end
