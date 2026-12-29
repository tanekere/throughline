-- Tasks that repeat (#24): the interval, the next date, and the one edit that opens
-- the task again, with its Undo.
return function(t)
  local tl, fn, fake, eq, test = t.tl, t.fn, t.fake, t.eq, t.test
  local D = os.date("%Y-%m-%d")
  local LAST = " [lastCompleted: " .. D .. "]"
  local function day(n) return fn.addDays(D, n) end

  test("intervals", function()
    for v, want in pairs({ daily = "Daily", Weekly = "Weekly", ["2w"] = "Every 2 weeks", ["3 d"] = "Every 3 days", ["1m"] = "Monthly", yearly = "Yearly" }) do
      eq(tl.intervalLabel(tl.intervalOf(v)), want)
    end
    for _, v in ipairs({ "fortnitely", "", "0d", "-1w", "2", "w", "1000d", "2w!" }) do eq(tl.intervalOf(v), nil, v) end
    eq(tl.intervalOf(nil), nil)
  end)

  test("the next date is after today, whole intervals on; short months clamp", function()
    local function n(base, iv, now) return tl.nextDate(base, tl.intervalOf(iv), now) end
    eq(n("2026-12-21", "weekly", "2026-12-28"), "2027-01-04")
    eq(n("2026-12-28", "weekly", "2026-12-28"), "2027-01-04")
    eq(n("2027-01-10", "weekly", "2026-12-28"), "2027-01-17") -- done early
    eq(n("2026-12-01", "3d", "2026-12-28"), "2026-12-31")
    eq(n("2026-12-27", "daily", "2026-12-28"), "2026-12-29")
    eq(n("2027-01-31", "monthly", "2027-01-31"), "2027-02-28")
    eq(n("2027-01-31", "monthly", "2027-03-01"), "2027-03-31")
    eq(n("2026-12-31", "2m", "2026-12-31"), "2027-02-28")
    eq(n("2024-02-29", "yearly", "2026-12-28"), "2027-02-28")
    eq(n("2024-12-28", "yearly", "2026-12-28"), "2027-12-28")
    eq(n("0001-01-31", "monthly", "2026-12-28"), "2026-12-31")
  end)

  local function repeats(text, want, state)
    fake.pages["Tasks/a"] = text
    local old, edit = tl.setTaskPageState("Tasks/a", state or "x")
    eq(fake.pages["Tasks/a"], want)
    eq(edit.repeated, true)
    eq(tl.setTaskPageState("Tasks/a", old, " ", edit), " ")
    eq(fake.pages["Tasks/a"], text)
  end

  test("finishing opens it again with the next dates, and Undo gives the text back", function()
    repeats("- [DOING] A [due: " .. day(-1) .. "] [repeat: weekly] [progress: 40]  \nnote\n",
      "- [ ] A [due: " .. day(6) .. "] [repeat: weekly]  " .. LAST .. "\nnote\n")
    repeats("- [ ] A [repeat: 2w]\n", "- [ ] A [repeat: 2w] [due: " .. day(14) .. "]" .. LAST .. "\n")
    -- the dates keep their distance and what is written with them
    repeats('- [ ] A [due: "' .. day(3) .. '"] [scheduled: ' .. day(1) .. " 14:00] [repeat: daily] [lastCompleted: 2026-01-01]\n",
      '- [ ] A [due: "' .. day(4) .. '"] [scheduled: ' .. day(2) .. " 14:00] [repeat: daily]" .. LAST .. "\n")
    repeats("- [ ] A [scheduled: " .. D .. "] [repeat: 1w]\n", "- [ ] A [scheduled: " .. day(7) .. "] [repeat: 1w]" .. LAST .. "\n")
  end)

  test("finished subtasks open again; cancelled ones, notes and code stay", function()
    repeats("- [ ] A [due: " .. D .. "] [repeat: daily]\n  goes on\n  - [x] one [completed: 2026-12-01]  \n    - [x] deep\n  - [CANCELLED] no\n"
        .. "  - [DOING] two\n  - note [x]\n    ```\n    - [x] code\n    ```\n\n- [x] another task\n",
      "- [ ] A [due: " .. day(1) .. "] [repeat: daily]\n  goes on" .. LAST .. "\n  - [ ] one  \n    - [ ] deep\n  - [CANCELLED] no\n"
        .. "  - [DOING] two\n  - note [x]\n    ```\n    - [x] code\n    ```\n\n- [x] another task\n")
    repeats("- [ ] A [due: " .. D .. "] [repeat: daily]\r\n  - [x] one\r\nend\r\n",
      "- [ ] A [due: " .. day(1) .. "] [repeat: daily]" .. LAST .. "\r\n  - [ ] one\r\nend\r\n")
  end)

  test("cancelling ends it, an unreadable interval closes it, and closed ones do not repeat", function()
    fake.pages["Tasks/a"] = "- [ ] A [repeat: weekly]\n"
    tl.setTaskPageState("Tasks/a", "CANCELLED")
    eq(fake.pages["Tasks/a"], "- [CANCELLED] A [repeat: weekly] [cancelled: " .. D .. "]\n")
    tl.setTaskPageState("Tasks/a", "x")
    eq(fake.pages["Tasks/a"], "- [x] A [repeat: weekly] [completed: " .. D .. "]\n")
    fake.pages["Tasks/a"] = "- [ ] A [repeat: fortnitely]\n"
    local _, edit = tl.setTaskPageState("Tasks/a", "x")
    eq(edit.unread, "fortnitely")
    eq(fake.pages["Tasks/a"], "- [x] A [repeat: fortnitely] [completed: " .. D .. "]\n")
  end)

  test("an Undo of a repeat on a task edited since writes nothing", function()
    fake.pages["Tasks/a"] = "- [ ] A [repeat: weekly]\n"
    local _, edit = tl.setTaskPageState("Tasks/a", "x")
    local now = string.gsub(fake.pages["Tasks/a"], " A ", " B ")
    fake.pages["Tasks/a"] = now
    eq(tl.setTaskPageState("Tasks/a", " ", " ", edit), nil)
    eq(fake.pages["Tasks/a"], now)
  end)

  test("a task on another page repeats too", function()
    fake.pages["J"] = "- [ ] first\n- [ ] water [repeat: 3d] [due: " .. D .. "]\n  - [x] can\n- [ ] last\n"
    local old, edit = tl.setTaskStateAt("J", 12, "water", "x")
    eq(fake.pages["J"], "- [ ] first\n- [ ] water [repeat: 3d] [due: " .. day(3) .. "]" .. LAST .. "\n  - [ ] can\n- [ ] last\n")
    eq(tl.setTaskStateAt("J", 12, "water", old, " ", edit), " ")
    eq(fake.pages["J"], "- [ ] first\n- [ ] water [repeat: 3d] [due: " .. D .. "]\n  - [x] can\n- [ ] last\n")
  end)

  test("choosing an interval gives a task without a date today's, in one edit", function()
    fake.pages["Tasks/a"] = "- [ ] A\n"
    local old, edit = tl.setTaskAttr("Tasks/a", "repeat", "weekly", nil, { "due", D })
    eq(fake.pages["Tasks/a"], "- [ ] A [repeat: weekly] [due: " .. D .. "]\n")
    eq(tl.undoAttr("Tasks/a", "repeat", old, "weekly", edit), true)
    eq(fake.pages["Tasks/a"], "- [ ] A\n")
    fake.pages["Tasks/a"] = "- [ ] A [scheduled: 2026-12-01]\n"
    tl.setTaskAttr("Tasks/a", "repeat", "weekly", nil, { "due", D })
    eq(fake.pages["Tasks/a"], "- [ ] A [scheduled: 2026-12-01] [repeat: weekly]\n")
  end)

  test("a date that cannot be read is never replaced", function()
    for _, due in ipairs({ "next friday", D .. ", after standup", "2026-13-45", '"soon"' }) do
      repeats("- [ ] A [due: " .. due .. "] [repeat: weekly]\n", "- [ ] A [due: " .. due .. "] [repeat: weekly]" .. LAST .. "\n")
    end
    repeats("- [ ] A [scheduled: soon] [repeat: weekly]\n", "- [ ] A [scheduled: soon] [repeat: weekly]" .. LAST .. "\n")
    repeats("- [ ] A [due: soon] [scheduled: " .. D .. "] [repeat: daily]\n",
      "- [ ] A [due: soon] [scheduled: " .. day(1) .. "] [repeat: daily]" .. LAST .. "\n")
    repeats("- [ ] A [due: " .. D .. "] [repeat: daily] [progress: nearly]\n  - [x] sub [completed: with Sam]\n",
      "- [ ] A [due: " .. day(1) .. "] [repeat: daily] [progress: nearly]" .. LAST .. "\n  - [ ] sub [completed: with Sam]\n")
  end)

  test("monthly on the 31st and yearly on 29 Feb come back to that day", function()
    local real = os.date
    local function done(now)
      os.date = function(f, ...) return f == "%Y-%m-%d" and select("#", ...) == 0 and now or real(f, ...) end
      local ok, err = pcall(tl.setTaskPageState, "Tasks/a", "x")
      os.date = real
      if not ok then error(err, 0) end
      return string.match(fake.pages["Tasks/a"], "%[due: ([^%]]+)"), string.match(fake.pages["Tasks/a"], "%[repeatDay: (%d+)")
    end
    fake.pages["Tasks/a"] = "- [ ] A [due: 2027-01-31] [repeat: monthly]\n"
    eq({ done("2027-01-31") }, { "2027-02-28", "31" })
    eq({ done("2027-02-28") }, { "2027-03-31" })
    eq({ done("2027-03-31") }, { "2027-04-30", "31" })
    -- moved by hand since: the new day counts
    fake.pages["Tasks/a"] = string.gsub(fake.pages["Tasks/a"], "2027%-04%-30", "2027-04-12")
    eq({ done("2027-04-12") }, { "2027-05-12" })
    fake.pages["Tasks/a"] = "- [ ] A [due: 2028-02-29] [repeat: yearly]\n"
    eq({ done("2028-02-29") }, { "2029-02-28", "29" })
    eq({ done("2031-02-28") }, { "2032-02-29" })
  end)

  test("a second click on Done at once does not repeat again", function()
    fake.pages["Tasks/a"] = "- [ ] A [due: " .. D .. "] [repeat: daily]\n"
    eq(tl.changeState("Tasks/a", "x"), true)
    local after = fake.pages["Tasks/a"]
    eq(tl.changeState("Tasks/a", "x"), false)
    eq(fake.pages["Tasks/a"], after)
    tl.doneClick = nil
  end)

  test("the overview counts the last time it was done, once", function()
    fake.pages["Projects/P"] = "---\ntags: project\n---\n"
    fake.tasks = { { tag = "task", ref = "Tasks/a@0", page = "Tasks/a", pos = 0, name = "a", state = " ",
      links = { "Projects/P" }, lastCompleted = "2026-12-24", ["repeat"] = "weekly" } }
    local d = fn.projectData("2026-12-25")[1]
    eq({ d.doneWeek, d.doneMonth, d.open }, { 1, 1, 1 })
  end)
end
