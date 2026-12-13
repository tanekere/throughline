-- Small text helpers: plain task text, project updates, link targets,
-- patterns and CSS selectors.
return function(t)
  local tl, fn, eq, test = t.tl, t.fn, t.eq, t.test

  test("plainText collapses whitespace", function()
    eq(tl.plainText("  Write  launch\tpost "), "Write launch post")
    eq(tl.plainText(nil), "")
  end)

  test("plainText drops attributes and bare links", function()
    eq(tl.plainText("Fix bug [due: 2026-12-01] [[Projects/Website]]"), "Fix bug")
    eq(tl.plainText("Wait [blockedBy: [[Tasks/x|X]]] for it"), "Wait for it")
  end)

  test("plainText keeps the alias of an aliased link", function()
    eq(tl.plainText("Call [[People/Ann|Ann]] about it"), "Call Ann about it")
  end)

  test("updatesOf reads dated update headings, newest first", function()
    local text = table.concat({
      "# Website",
      "## Updates",
      "### 2026-10-19 [health: at-risk]",
      "Slipping.",
      "Second line.",
      "",
      "### 2026-11-02 Back [health: On Track]",
      "Back on.",
      "## Notes",
      "not part of an update",
    }, "\n")
    local ups = tl.updatesOf(text)
    eq(#ups, 2, "count")
    eq({ ups[1].date, ups[1].health, ups[1].text }, { "2026-11-02", "on-track", "Back on." })
    eq({ ups[2].date, ups[2].health, ups[2].text }, { "2026-10-19", "at-risk", "Slipping.\nSecond line." })
  end)

  test("updatesOf ignores headings without a health attribute", function()
    eq(#tl.updatesOf("### 2026-10-19\ntext\n## 2026-10-20 notes\n"), 0)
  end)

  test("splitLines drops only the empty string a final newline leaves", function()
    eq(fn.splitLines("a\nb\n"), { "a", "b" })
    eq(fn.splitLines("a\n\nb"), { "a", "", "b" })
    eq(fn.splitLines("a\n\n"), { "a", "" })
    eq(fn.splitLines(""), {})
    eq(fn.splitLines(nil), {})
  end)

  test("escapePattern makes any text match itself", function()
    local s = "Projects/a.b (c) [d] 50% e-f+g*h?i^j$"
    eq(string.match(s, "^" .. fn.escapePattern(s) .. "$"), s)
  end)

  test("linkTarget gives the page of a link value in any wrapping", function()
    eq(fn.linkTarget("[[Tasks/x|Do X]]"), "Tasks/x")
    eq(fn.linkTarget("Tasks/x"), "Tasks/x")
    eq(fn.linkTarget('"[[Tasks/x]]"'), "Tasks/x")
    eq(fn.linkTarget({ page = "Tasks/x" }), "Tasks/x")
    eq(fn.linkTarget({ "Tasks/x" }), "Tasks/x")
    eq(fn.linkTarget(""), nil)
    eq(fn.linkTarget(nil), nil)
  end)

  -- #8: a value holding " or \ made the selector invalid. The escaping
  -- itself is the browser's CSS.escape (faked in fake_sb.lua per the spec).
  test("attrSelector quotes a CSS.escape'd value", function()
    eq(fn.attrSelector("data-page", "Tasks/x"), '[data-page="Tasks\\/x"]')
    eq(fn.attrSelector("data-page", 'Tasks/say "hi"'), '[data-page="Tasks\\/say\\ \\"hi\\""]')
    eq(fn.attrSelector("data-col", "a\\b"), '[data-col="a\\\\b"]')
  end)
end
