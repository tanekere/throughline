-- Small text helpers: plain task text, project updates, link targets,
-- patterns and CSS selectors.
return function(t)
  local tl, fn, eq, test, fake = t.tl, t.fn, t.eq, t.test, t.fake

  test("plainText collapses whitespace", function()
    eq(tl.plainText("  Write  launch\tpost "), "Write launch post")
    eq(tl.plainText(nil), "")
  end)

  -- #76: the board is wider than the text column, so no element round it may
  -- clip it, whatever another library makes of SilverBullet's wrapper
  test("the stylesheet lets a board out of SilverBullet's widget wrapper", function()
    local f = assert(io.open(string.match(arg[0], "^(.*)[/\\]") .. "/../Throughline.md"))
    local page = f:read("*a")
    f:close()
    eq(string.find(page, "#sb-main .cm-editor .sb-lua-wrapper:has(> .sb-lua-directive-block > div > .content > .tl-board) { overflow: visible; }", 1, true) ~= nil, true)
  end)

  -- Space Lua: a local that is assigned no value reads the global of its name
  -- (the head of throughline.lua). Plain Lua gives nil, so look at the source.
  test("no local named as a Space Lua global is assigned after its declaration", function()
    local GLOBALS = {}
    for w in string.gmatch("asset client command config date dom each editor embed error event http icon identity index jq js language load lua "
      .. "markdown math mq net next object os print query schema search select service share shell some space string sync syntax system "
      .. "table tag tags template templates theme type view widget widgets yaml", "%w+") do GLOBALS[w] = true end
    local n = 0
    for line in io.lines(string.match(arg[0], "^(.*)[/\\]") .. "/../throughline.lua") do
      n = n + 1
      -- statements, not `local a = 1`, a table's fields nor comments
      for before, names, after in string.gmatch(" " .. line, "([%w_]*[%s;]+)(%a[%w_]*[%w_, ]*) = ([^=].*)") do
        local field = string.find(after, ",%s*$") and not string.find(names, ",") or string.find(line, "[{(].*" .. names .. " = ")
        if not field and not string.find(before .. names, "local ", 1, true) and not string.find(line, "^%s*%-%-") then
          for name in string.gmatch(names, "[%w_]+") do
            if GLOBALS[name] then error("line " .. n .. ": " .. line, 0) end
          end
        end
      end
    end
    eq(n > 5000, true)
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

  test("titleText: a task that is only links goes by them, one without text by its page (E23)", function()
    local function title(text) return tl.titleText(text, "Tasks/the-page") end
    eq(title("Call [[People/Bob]] about invoice [[Projects/Lab]]"), "Call Bob about invoice")
    eq(title("read [[Notes/Plan#Costs]], [[top]]"), "read Plan, top")
    eq(title("Ring [[People/Bob@12]], [[People/Ann@L3C4]], [[People/Eve$tel]]"), "Ring Bob, Ann, Eve")
    eq(title("Fix ![[shot.png]] the ![[a/b.png|200]] header"), "Fix the header")
    eq(title("![[shot.png]]"), "the-page")
    eq(title("[[Projects/Lab|the lab]] visit"), "the lab visit")
    eq(title("[[Projects/Lab]]"), "the-page")
    eq(title("[[People/Bob]] [[Projects/Lab]] [due: 2026-12-31]"), "Bob")
    eq(title("[[People/Bob]] [[People/Ann]]"), "Bob Ann")
    eq(title("[[People/Bob|the boss]] [[Projects/Lab]]"), "the boss")
    eq(title("[blockedBy: [[Tasks/x]]]"), "the-page")
    eq({ title(""), title(nil), tl.titleText("", "index") }, { "the-page", "the-page", "index" })
  end)

  test("a link to a project outside the project folder is left out of titles too (E23)", function()
    local function title() return tl.titleText("Call [[People/Bob]] [[Work/Relaunch]]", "Tasks/x") end
    eq(title(), "Call Bob Relaunch")
    fake.pages["Work/Relaunch"] = "---\ntags: project\n---\n"
    eq(title(), "Call Bob Relaunch") -- kept until a page is indexed
    event.dispatch("page:indexed", "Work/Relaunch")
    eq(title(), "Call Bob")
    eq(tl.titleText("[[Work/Relaunch#Goals]]", "Tasks/x"), "x")
    fake.pages["Work/Relaunch"] = nil
    event.dispatch("file:deleted", "Work/Relaunch.md")
    eq(title(), "Call Bob Relaunch")
  end)

  test("a page indexed while the projects are asked for: the older set is not kept", function()
    fake.pages["Work/Relaunch"] = "x"
    local list = tl.projectList
    tl.projectList = function()
      local before = list()
      fake.pages["Work/Relaunch"] = "---\ntags: project\n---\n"
      event.dispatch("page:indexed", "Work/Relaunch")
      return before
    end
    eq(tl.projectPages(), {})
    tl.projectList = list
    eq(tl.projectPages(), { ["Work/Relaunch"] = true })
  end)

  test("wordsOf blanks code and comments, and nothing else", function()
    local L = "[[Projects/X]]"
    local function links(text)
      local words = tl.wordsOf(text)
      eq({ #words, select(2, string.gsub(words, "\n", "")) }, { #text, select(2, string.gsub(text, "\n", "")) }, text)
      return select(2, string.gsub(words, "%[%[Projects/X%]%]", ""))
    end
    for _, text in ipairs({
      "a `L` b", "a ``x ` L`` b", "a `x\n  L y` b", "a `x\\` L" .. " `", "- [ ] t\n  see `L` x",
      "a <!-- L --> b", "- [ ] t\n  <!-- L -->", "- [ ] t\n<!--\nold: L\n-->", "- [ ] t\n  <!--\n\n  - L\n  -->\n", "<!-- ` -->x<!-- L ` -->",
      "```\nL\n```", "~~~ lua\nL\n```\nL\n~~~", "````\n```\nL\n````", "- [ ] t\n  ```\n  L\n  ```", "- ~~~\n  L", "```\nL", "> ```\n> L\n> ```",
      "text\n\n    L", "- [ ] t\n\n      L", "-      L", "\tL", "a `L`\r\nb\r\n",
    }) do eq(links((string.gsub(text, "L", L))), text == "a `x\\` L `" and 1 or 0, text) end
    for _, text in ipairs({
      "L", "a ` L", "a `` L ` b", "a \\`L\\` b", "a ` b\n\nL ` c", "- a ` b\n- L ` c", "a <!-- L", "a <!-- L\n\nb -->", "  <!-- L", "a `<!--` L `-->`",
      "<!-- ` --> L `", "- [ ] t\n      L", "```\nx\n```\nL", "- ```\n  x\n\nL", "> ```\n> x\n\nL", "- <!-- x\n\nL\n\n<!-- y -->", "<!--\nx\n--> L",
      "---\na:\n    - L\n---\n", "- a\n    - L", "\t- a\n\n1. b\n\n   L", "-\t[ ] a\n\t- [ ] b L", "1.\ta\n\n\tL", "-\ta\n\t-\tb\n\t\t- L", "a \\\\ L",
    }) do eq(links((string.gsub(text, "L", L))), 1, text) end
  end)

  test("linkTo: brackets in a title do not end the link", function()
    local function alias(title) return tl.linkTo("Tasks/x", title) end
    eq(alias("a | b"), "[[Tasks/x|a | b]]")
    eq(alias("fix arr[0] now"), "[[Tasks/x|fix arr[0] now]]")
    eq(alias("a ]] end"), "[[Tasks/x|a ] ] end]]")
    eq(alias("a ]]]] end"), "[[Tasks/x|a ] ] ] ] end]]")
    eq(alias("arr[0]"), "[[Tasks/x|arr[0] ]]")
    eq(alias("x]]"), "[[Tasks/x|x] ] ]]")
  end)
end
