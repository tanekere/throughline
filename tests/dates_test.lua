-- Dates and durations. Day numbers checked against Python's datetime.
return function(t)
  local fn, eq, test = t.fn, t.eq, t.test

  test("dayNumber counts days since 1970-01-01", function()
    eq(fn.dayNumber("1970-01-01"), 0)
    eq(fn.dayNumber("1969-12-31"), -1)
    eq(fn.dayNumber("2000-02-29"), 11016)
    eq(fn.dayNumber("2000-03-01"), 11017)
    eq(fn.dayNumber("2024-12-31"), 20088)
    eq(fn.dayNumber("2026-12-13"), 20800)
    eq(fn.dayNumber("2100-03-01"), 47541)
  end)

  test("dayNumber reads the date at the start of a timestamp", function()
    eq(fn.dayNumber("2026-12-13T09:30:00"), 20800)
  end)

  test("dayNumber is nil for anything that is not a date", function()
    eq(fn.dayNumber(nil), nil)
    eq(fn.dayNumber(""), nil)
    eq(fn.dayNumber("13.12.2026"), nil)
    eq(fn.dayNumber("2026-1-5"), nil)
  end)

  test("isoOf turns day numbers back into dates", function()
    eq(fn.isoOf(0), "1970-01-01")
    eq(fn.isoOf(-1), "1969-12-31")
    eq(fn.isoOf(11016), "2000-02-29")
    eq(fn.isoOf(20800), "2026-12-13")
    eq(fn.isoOf(47541), "2100-03-01")
  end)

  test("addDays crosses month, year and leap-day boundaries", function()
    eq(fn.addDays("2024-12-31", 1), "2025-01-01")
    eq(fn.addDays("2024-02-28", 1), "2024-02-29")
    eq(fn.addDays("2023-02-28", 1), "2023-03-01")
    eq(fn.addDays("2026-03-01", -1), "2026-02-28")
  end)

  test("weekStart is the Monday on or before the date", function()
    eq(fn.weekStart("2026-12-13"), "2026-12-07") -- Sunday
    eq(fn.weekStart("2026-12-07"), "2026-12-07") -- Monday
    eq(fn.weekStart("2026-12-08"), "2026-12-07") -- Tuesday
    eq(fn.weekStart("2026-01-01"), "2025-12-29") -- Thursday
  end)

  test("ago words the age of a date", function()
    local now = "2026-12-13"
    eq(fn.ago(nil, now), "never")
    eq(fn.ago("2026-12-13", now), "today")
    eq(fn.ago("2026-12-12T23:00", now), "yesterday")
    eq(fn.ago("2026-12-03", now), "10 days ago")
    eq(fn.ago("2026-11-15", now), "4 weeks ago")
    eq(fn.ago("2026-06-13", now), "6 months ago")
  end)

  test("minutesOf reads hours and minutes", function()
    eq(fn.minutesOf("2h30m"), 150)
    eq(fn.minutesOf("1.5h"), 90)
    eq(fn.minutesOf("45m"), 45)
    eq(fn.minutesOf("2H 15M"), 135)
    eq(fn.minutesOf("2"), 120)
    eq(fn.minutesOf("0.25"), 15)
  end)

  test("minutesOf reads what people write, whole or not at all (E18)", function()
    for text, want in pairs({ ["1h30"] = 90, ["1h 30"] = 90, ["1,5h"] = 90, ["1,5"] = 90, ["90 min"] = 90, ["2 hours"] = 120,
      ["1h, 30m"] = 90, ["1 hour and 30 minutes"] = 90, [" 2h  5 mins "] = 125, ["30m 1h"] = 90, ["0"] = 0,
      [".5h"] = 30, [",5h"] = 30, ["1h 30m."] = 90, ["2h."] = 120, ["0,125h"] = 7.5 }) do
      eq(fn.minutesOf(text), want, text)
    end
    for _, text in ipairs({ "1:30", "about 2h", "2h?", "2h meeting", "1h30:15", "1h1.5", "30m5", "h", "1.2.3h", "2d", "-2h", "1,000m", "1h 1,000m", ".", "1h.." }) do
      eq(fn.minutesOf(text), nil, text)
    end
  end)

  test("minutesOf is 0 for no text, nil for unreadable text", function()
    eq(fn.minutesOf(nil), 0)
    eq(fn.minutesOf(""), 0)
    eq(fn.minutesOf("soon"), nil)
  end)

  test("fmtMinutes writes hours and minutes, rounded", function()
    eq(fn.fmtMinutes(0), "–")
    eq(fn.fmtMinutes(nil), "–")
    eq(fn.fmtMinutes(45), "45m")
    eq(fn.fmtMinutes(120), "2h")
    eq(fn.fmtMinutes(150), "2h 30m")
    eq(fn.fmtMinutes(89.6), "1h 30m")
  end)
end
