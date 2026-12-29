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

  local WAITS = "- [[Tasks/a]] waits for Bob\n  - call Monday\n    - [[Tasks/d]]\n"

  test("a note that names a card is not moved, nor added to (S1)", function()
    local function page(tasks, later) return "## Tasks\n" .. tasks .. "\n## Notes\n" .. WAITS .. "\n## Later\n" .. later end
    eq((move(page("- [[Tasks/a]]\n- [[Tasks/b]]\n", "- [[Tasks/c]]\n"), "Tasks/a", "a", nil, "Tasks/c")),
      page("- [[Tasks/b]]\n", "- [[Tasks/c]]\n- [[Tasks/a]]\n"))
    -- the card above is only in the note: both go to the task list
    eq((move(page("- [[Tasks/b]]\n", ""), "Tasks/e", "e", nil, "Tasks/d", cards("a", "d"))),
      page("- [[Tasks/b]]\n- [[Tasks/a|a]]\n- [[Tasks/d|d]]\n- [[Tasks/e|e]]\n", ""))
    -- without a Tasks heading too
    local T = "## Notes\n" .. WAITS
    eq((move(T, "Tasks/a", "a", nil, nil, {})), T .. "\n## Tasks\n\n- [[Tasks/a|a]]\n")
  end)

  test("an item with more text moves in the task list, but not out of it", function()
    eq((move("## Tasks\n- [[Tasks/a]] waits\n  - n\n- [[Tasks/b]]\n", "Tasks/a", "a", nil, "Tasks/b")),
      "## Tasks\n- [[Tasks/b]]\n- [[Tasks/a]] waits\n  - n\n")
    eq((move("## Tasks\n- [[Tasks/a]] waits\n  - n\n\n## Later\n1. [[Tasks/b]]\n", "Tasks/a", "a", nil, "Tasks/b")),
      "## Tasks\n\n## Later\n1. [[Tasks/b]]\n2. [[Tasks/a|a]]\n   - [[Tasks/a]] waits\n     - n\n")
    -- a card nested in it stays listed
    eq((move("## Tasks\n1. [[Tasks/a]] waits\n   for Bob\n   - [[Tasks/b]]\n     - n\n\n## Later\n- [[Tasks/d]]\n", "Tasks/a", "a", "Tasks/d")),
      "## Tasks\n\n## Later\n- [[Tasks/a|a]]\n  1. [[Tasks/a]] waits\n     for Bob\n  - [[Tasks/b]]\n    - n\n- [[Tasks/d]]\n")
    -- and back: its text comes along
    eq((move("## Tasks\n- [[Tasks/c]]\n\n## Later\n- [[Tasks/b]]\n- [[Tasks/a|a]]\n  - [[Tasks/a]] waits\n", "Tasks/a", "a", "Tasks/c")),
      "## Tasks\n- [[Tasks/a|a]]\n  - [[Tasks/a]] waits\n- [[Tasks/c]]\n\n## Later\n- [[Tasks/b]]\n")
  end)

  test("a numbered item stays one when the 1. above it goes, or it comes first", function()
    local N = "- [[Tasks/a]]\n  - [[Tasks/b]]\n    1. [[Tasks/c]]\n    2. [[Tasks/d]]\n"
    eq((move(N, "Tasks/c", "c", "Tasks/b")), "- [[Tasks/a]]\n  - [[Tasks/c]]\n  - [[Tasks/b]]\n    1. [[Tasks/d]]\n")
    eq((move(N, "Tasks/d", "d", "Tasks/c")), "- [[Tasks/a]]\n  - [[Tasks/b]]\n    1. [[Tasks/d]]\n    1. [[Tasks/c]]\n")
    eq((move("text\n1. [[Tasks/a]]\n2. [[Tasks/b]]\n3. [[Tasks/c]]\n", "Tasks/a", "a", nil, "Tasks/b")),
      "text\n1. [[Tasks/b]]\n1. [[Tasks/a]]\n3. [[Tasks/c]]\n")
    -- a paragraph of an item above does not end the list
    for _, more in ipairs({ "\n   details of a\n", "   - sub\n\n   details\n", "lazy\n\n   one\n\n   two\nlazy\n" }) do
      local L = "## Tasks\n1. [[Tasks/a]]\n" .. more
      eq((move(L .. "2. [[Tasks/b]]\n3. buy cement\n4. [[Tasks/c]]\n", "Tasks/b", "b", nil, "Tasks/c")),
        L .. "3. buy cement\n4. [[Tasks/c]]\n2. [[Tasks/b]]\n")
    end
    -- one that is in no item does
    eq((move("1. [[Tasks/a]]\n\ntext\n1. [[Tasks/b]]\n2. buy\n3. [[Tasks/c]]\n", "Tasks/b", "b", nil, "Tasks/c")),
      "1. [[Tasks/a]]\n\ntext\n1. buy\n3. [[Tasks/c]]\n1. [[Tasks/b]]\n")
    -- not under a heading, a blank line or in a longer list
    eq((move("# T\n1. [[Tasks/a]]\n2. [[Tasks/b]]\n   - n\n3. [[Tasks/c]]\n", "Tasks/a", "a", nil, "Tasks/c")),
      "# T\n2. [[Tasks/b]]\n   - n\n3. [[Tasks/c]]\n1. [[Tasks/a]]\n")
  end)

  test("of two lines with only the link the first one is the card's, and moves", function()
    eq((move("- [[Tasks/a]]\n- [[Tasks/b]]\n\n## Later\n- [[Tasks/c]]\n- [[Tasks/a|A]]\n", "Tasks/a", "a", nil, "Tasks/b")),
      "- [[Tasks/b]]\n- [[Tasks/a]]\n\n## Later\n- [[Tasks/c]]\n- [[Tasks/a|A]]\n")
  end)

  test("a card added between numbered groups does not turn the next into text", function()
    eq((move("## Tasks\n1. Group 1\n   - [[Tasks/a]]\n2. Group 3\n", "Tasks/c", "c")),
      "## Tasks\n1. Group 1\n   - [[Tasks/a]]\n2. [[Tasks/c|c]]\n2. Group 3\n")
  end)

  -- Pages with one to three lists, with a Tasks heading or without, notes that
  -- name cards before, between and after them, and cards in three columns. A drop
  -- leaves each column as it was seen, but for the card that moved; no line is
  -- lost or changed, and notes and updates are byte for byte as they were.
  test("after a drop the board shows what was seen (random pages)", function()
    local seed = 11
    local function rnd(n) seed = (seed * 16807) % 2147483647; return seed % n + 1 end
    local NAMES = { "a", "b", "c", "d", "e", "f", "g", "h" }
    -- each card's line, how often each line is there, the notes and updates, how
    -- many numbered lines are text of the item above them, and the numbers of the
    -- lines that are no cards
    local function read(text)
      local at, plain, more, all, kept, n, part, noted = {}, {}, {}, {}, {}, 0, "", false
      local open, blank, joined, numbers = {}, true, 0, {}
      for l in string.gmatch(text, "([^\n]*)\n") do
        n = n + 1
        part = string.match(l, "^## (.*)$") or part
        if string.find(part, "^Notes") or part == "Updates" then
          kept[part] = (kept[part] or "") .. l .. "\n"
        else
          local ind, num = string.match(l, "^( *)(%d+)%. ")
          if num and num ~= "1" and not blank then
            local inList = false
            for _, o in ipairs(open) do inList = inList or o.num end
            if not inList then joined = joined + 1 end
          end
          if num and string.find(l, "buy", 1, true) then numbers[string.match(l, "buy.*")] = num end
          ind = ind or string.match(l, "^( *)[-*] ")
          if ind then
            while #open > 0 and open[#open].ind >= #ind do table.remove(open) end
            table.insert(open, { ind = #ind, num = num ~= nil })
          elseif string.find(l, "^%S") then open = {} end
          blank = l == "" or string.find(l, "^#") ~= nil
          local bare = string.gsub(string.gsub(string.gsub(l, "^%s+", ""), "^[-*] ", ""), "^%d+%. ", "")
          all[bare] = (all[bare] or 0) + 1
          local p, rest = string.match(bare, "^%[%[Tasks/(%w)|%w%]%](.*)$")
          -- what is under a note is the note's
          if not string.find(l, "^ ") then noted = p and rest ~= "" and part ~= "Tasks" end
          if noted then p = nil end
          if p and rest == "" and part ~= "Tasks" then plain[p] = plain[p] or n
          elseif p and rest == "" then at[p] = at[p] or n
          elseif p and part == "Tasks" then more[p] = more[p] or n end
        end
      end
      for p, i in pairs(more) do at[p] = at[p] or i end
      for p, i in pairs(plain) do at[p] = at[p] or i end
      -- a new "## Tasks" at the end has a blank line above it
      for k, v in pairs(kept) do kept[k] = string.gsub(v, "\n+$", "") end
      return at, all, kept, joined, numbers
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
      local col, free, out, notes, holds, twice = {}, {}, { "text", "" }, 0, {}, {}
      local function add(l) table.insert(out, l) end
      local function name() return NAMES[rnd(#NAMES)] end
      local function link(n) return "[[Tasks/" .. n .. "|" .. n .. "]]" end
      local function note()
        if rnd(2) == 1 then return end
        notes = notes + 1
        add("## Notes " .. notes)
        for _ = 1, rnd(3) do
          add(({ "- ", "* ", "1. " })[rnd(3)] .. link(name()) .. " waits for Bob")
          if rnd(2) == 1 then add("   - call Monday"); add("     - " .. link(name())) end
        end
        add("")
      end
      for _, n in ipairs(NAMES) do col[n] = rnd(3); table.insert(free, rnd(#free + 1), n) end
      local headed = rnd(3) > 1
      note()
      for list = 1, rnd(3) do
        add("## " .. ({ headed and "Tasks" or "Now", "Later", "Some day" })[list])
        add("")
        local kind = rnd(3)
        for i = 1, rnd(4) - 1 do
          local mark = ({ "- ", "* ", i .. ". " })[kind]
          local n = table.remove(free)
          if n then
            add(mark .. link(n) .. (rnd(4) == 1 and " asked" or ""))
            if rnd(3) == 1 then add("   - note on " .. n) end
            local sub, k = rnd(2) == 1, 0
            for _ = 1, rnd(3) - 1 do
              local under = rnd(2) == 1 and table.remove(free)
              if under then k = k + 1; add("   " .. (sub and k .. ". " or "- ") .. link(under)); holds[n] = true end
            end
          end
          if rnd(4) == 1 then add(""); add("   more on it") end
          if rnd(3) == 1 then add((kind == 3 and i .. ". " or mark) .. "buy " .. #out) end
          -- one more line for a card that has one
          if rnd(6) == 1 then
            local again = name()
            add(mark .. link(again) .. (rnd(2) == 1 and " again" or "")); twice[again] = true
          end
        end
        add("")
        note()
      end
      for _, l in ipairs({ "## Updates", "### 2026-12-20 [health: on-track]", "```", "# run", "```", "- [[Tasks/a|a]] is done" }) do add(l) end
      local text = table.concat(out, "\n") .. "\n"
      local at, was, kept, joined, numbers = read(text)
      local moved, key = name(), rnd(3)
      -- it would leave a line that comes first
      for _ = 1, 50 do if twice[moved] then moved = name() end end
      if twice[moved] then moved = nil end
      if moved then
      local want = {}
      for k = 1, 3 do
        want[k] = {}
        for _, n in ipairs(column(col, k, at)) do if n ~= moved then table.insert(want[k], n) end end
      end
      local place = rnd(#want[key] + 1)
      local above = {}
      for i = 1, place - 1 do table.insert(above, want[key][i]) end
      local function page(n) return n and "Tasks/" .. n end
      local before, after = page(want[key][place]), page(want[key][place - 1])
      table.insert(want[key], place, moved)
      local now = move(text, page(moved), moved, before, after, cards(table.unpack(above)))
      col[moved] = key
      local at2, is, kept2, joined2, numbers2 = read(now)
      eq({ run, joined2 }, { run, joined }, text .. "=>\n" .. now)
      local got = {}
      for k = 1, 3 do got[k] = column(col, k, at2) end
      -- cards under the moved one go along, and stay listed
      if not holds[moved] then eq({ run, got }, { run, want }, text .. "=>\n" .. now) end
      for p in pairs(at) do eq({ run, p, at2[p] ~= nil }, { run, p, true }, text .. "=>\n" .. now) end
      -- a number changes only where the line would become text
      for l, num in pairs(numbers) do
        if numbers2[l] ~= num then
          local back = string.gsub(now, "%d+%. " .. l .. "\n", num .. ". " .. l .. "\n")
          local _, _, _, joined3 = read(back)
          eq({ run, l, numbers2[l], joined3 > joined2 }, { run, l, "1", true }, text .. "=>\n" .. now)
        end
      end
      for l, c in pairs(was) do
        -- a line with only the link may be new
        if l ~= "" and (is[l] or 0) < c then eq({ run, l, is[l] }, { run, l, c }) end
      end
      eq({ run, kept2 }, { run, kept })
      end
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
    -- in HTML comments, closed, not closed and in a code block
    eq(tl.headingsIn({ "<!--", "```", "# A", "-->", "# B", "<!-- x -->", "# C", "```", "<!--", "```", "# D", "-->", "<!--", "# E" }),
      { [5] = 1, [7] = 1, [11] = 1, [14] = 1 })
    eq(#tl.updatesOf("### 2026-12-20 [health: on-track]\none\n```\n# run\n```\ntwo\n#tag\n"), 1)
    eq(tl.updatesOf("### 2026-12-20 [health: on-track]\none\n```\n# run\n```\ntwo\n## Next\n")[1].text, "one\n```\n# run\n```\ntwo")
  end)
end
