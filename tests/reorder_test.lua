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
      "# W\n\n- [[Tasks/b|b]]\n- [[Tasks/d|d]]\n- [[Tasks/e|e]]\n- [[Tasks/a|a]]\n- [[Tasks/c|c]]\n\nafter\n")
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

  test("cards that are not listed go after the listed one above them, in any list", function()
    local two = "## Tasks\n\n- [[Tasks/a|a]]\n\n## Later\n\n%s[[Tasks/b|b]]\n"
    eq((move(string.format(two, "- "), "Tasks/d", "d", nil, "Tasks/c", cards("a", "b", "c"))),
      string.format(two, "- ") .. "- [[Tasks/c|c]]\n- [[Tasks/d|d]]\n")
    eq((move(string.format(two, "1. "), "Tasks/d", "d", nil, "Tasks/c", cards("a", "b", "c"))),
      string.format(two, "1. ") .. "2. [[Tasks/c|c]]\n3. [[Tasks/d|d]]\n")
    -- under the moved card itself: not along with it
    eq((move("- [[Tasks/a|a]]\n  - [[Tasks/b|b]]\n", "Tasks/a", "a", nil, "Tasks/c", cards("b", "c"))),
      "- [[Tasks/c|c]]\n- [[Tasks/a|a]]\n  - [[Tasks/b|b]]\n")
    -- finished ones, without a title, are not added
    eq((move(LIST, "Tasks/f", "f", nil, "Tasks/e", { { page = "Tasks/a" }, { page = "Tasks/e" } })),
      "# W\n\n- [[Tasks/a|a]]\n- [[Tasks/f|f]]\n- [[Tasks/b|b]]\n- [[Tasks/c|c]]\n\nafter\n")
  end)

  -- Pages with one to three lists, links in other sections and in updates, and
  -- cards in three columns: a drop leaves each column as it was seen, but for
  -- the card that moved, and no line is lost, changed or taken from an update.
  test("after a drop the board shows what was seen (random pages)", function()
    local seed = 11
    local function rnd(n) seed = (seed * 16807) % 2147483647; return seed % n + 1 end
    local NAMES = { "a", "b", "c", "d", "e", "f", "g", "h" }
    -- where the page lists each: the updates come last, under their heading
    local function lines(text)
      local at, all, n = {}, {}, 0
      for l in string.gmatch(string.match(text, "^(.*)## Updates"), "([^\n]*)\n") do
        n = n + 1
        local p = string.match(l, "^%s*[-*%d.]+ %[%[Tasks/(%w)|")
        if p and not at[p] then at[p] = n end
        local bare = string.gsub(string.gsub(l, "^%s*[-*] ", ""), "^%s*%d+%. ", "")
        all[bare] = (all[bare] or 0) + 1
      end
      return at, all
    end
    local function column(col, key, at)
      local out = {}
      for i, n in ipairs(NAMES) do
        if col[n] == key then table.insert(out, { n = n, k = at[n] or 1000 + i }) end
      end
      table.sort(out, function(x, y) return x.k < y.k end)
      for i, x in ipairs(out) do out[i] = x.n end
      return out
    end
    for run = 1, 1500 do
      local col, free, out = {}, {}, { "text", "" }
      for _, n in ipairs(NAMES) do col[n] = rnd(3); table.insert(free, rnd(#free + 1), n) end
      for list = 1, rnd(3) do
        table.insert(out, "## " .. ({ "Tasks", "Later", "Notes" })[list])
        table.insert(out, "")
        local mark = ({ "- ", "* ", "1. " })[rnd(3)]
        for _ = 1, rnd(4) - 1 do
          local n = table.remove(free)
          if n then
            table.insert(out, mark .. "[[Tasks/" .. n .. "|" .. n .. "]]" .. (list == 3 and " waits" or ""))
            if rnd(3) == 1 then table.insert(out, "   - note on " .. n) end
          end
        end
        table.insert(out, "")
      end
      local updates = "## Updates\n### 2026-12-20 [health: on-track]\n```\n# run\n```\n- [[Tasks/a|a]] is done\n- [[Tasks/h|h]] too\n"
      local text = table.concat(out, "\n") .. "\n" .. updates
      local at, was = lines(text)
      local name, key = NAMES[rnd(#NAMES)], rnd(3)
      local want = {}
      for k = 1, 3 do
        want[k] = {}
        for _, n in ipairs(column(col, k, at)) do if n ~= name then table.insert(want[k], n) end end
      end
      local place = rnd(#want[key] + 1)
      local above = {}
      for i = 1, place - 1 do table.insert(above, want[key][i]) end
      local function page(n) return n and "Tasks/" .. n end
      local before, after = page(want[key][place]), page(want[key][place - 1])
      table.insert(want[key], place, name)
      local now = move(text, page(name), name, before, after, cards(table.unpack(above)))
      col[name] = key
      local at2, is = lines(now)
      local got = {}
      for k = 1, 3 do got[k] = column(col, k, at2) end
      eq({ run, got }, { run, want })
      for l, c in pairs(was) do if l ~= "" then eq({ run, l, is[l] }, { run, l, c }) end end
      eq(string.sub(now, -#updates), updates)
    end
  end)

  test("a # in a code block or a #tag does not end an update (N1)", function()
    local T = "## Tasks\n- [[Tasks/a]]\n\n"
    local function stays(upd)
      eq((move(T .. upd, "Tasks/u", "u", "Tasks/a")), "## Tasks\n- [[Tasks/u|u]]\n- [[Tasks/a]]\n\n" .. upd)
    end
    stays("## Updates\n### 2026-12-20 [health: on-track]\n```\n# run\n```\n- [[Tasks/u]] is done\n")
    stays("## Updates\n### 2026-12-20 [health: on-track]\nhow\n  ~~~sh\n# run\n  ~~~\n- [[Tasks/u]] is done\n")
    stays("### 2026-12-20 [health: on-track]\n#release\n- [[Tasks/u]] is done\n")
    eq(tl.headingsIn({ "# A", "#b", "```", "## C", "``", "```", "## D", "####### E", "- ```", "  x", "# F" }),
      { [1] = 1, [7] = 2, [11] = 1 }) -- F: the code block ended with its item
    eq(#tl.updatesOf("### 2026-12-20 [health: on-track]\none\n```\n# run\n```\ntwo\n#tag\n"), 1)
    eq(tl.updatesOf("### 2026-12-20 [health: on-track]\none\n```\n# run\n```\ntwo\n## Next\n")[1].text, "one\n```\n# run\n```\ntwo")
  end)
end
