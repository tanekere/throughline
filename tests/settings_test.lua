-- Folder settings and new project names (#7).
return function(t)
  local tl, fn, fake, eq, test = t.tl, t.fn, t.fake, t.eq, t.test

  test("folder settings default to Tasks/ and Projects/", function()
    eq(tl.taskFolder(), "Tasks/")
    eq(tl.projectFolder(), "Projects/")
  end)

  test("a folder setting gets its trailing slash and loses its spaces", function()
    fake.config["throughline.projectFolder"] = "Projects"
    eq(tl.projectFolder(), "Projects/")
    fake.config["throughline.projectFolder"] = "  Work/Projects/  "
    eq(tl.projectFolder(), "Work/Projects/")
  end)

  test("an empty folder setting means the default", function()
    fake.config["throughline.taskFolder"] = ""
    eq(tl.taskFolder(), "Tasks/")
    fake.config["throughline.taskFolder"] = "   "
    eq(tl.taskFolder(), "Tasks/")
  end)

  test("a changed setting is read again", function()
    local get = fn.folderSetting("test.folder", "D/")
    eq(get(), "D/")
    fake.config["test.folder"] = "A"
    eq(get(), "A/")
    fake.config["test.folder"] = "B"
    eq(get(), "B/")
    fake.config["test.folder"] = nil
    eq(get(), "D/")
  end)

  -- SilverBullet can run a second render while the first waits inside a
  -- string function; the second must not see a half-made value.
  test("a folder setting read while it is being worked out is never nil (#60)", function()
    fake.config["test.folder"] = "A"
    local get = fn.folderSetting("test.folder", "D/")
    local gsub, inner, busy = string.gsub, {}, false
    string.gsub = function(...)
      if not busy then
        busy = true
        table.insert(inner, get() or "nil")
        busy = false
      end
      return gsub(...)
    end
    local ok, outer = pcall(get)
    string.gsub = gsub
    eq(ok, true)
    eq(outer, "A/")
    eq(inner, { "A/" })
  end)

  test("New project writes the page under the project folder", function()
    fake.config["throughline.projectFolder"] = "Areas"
    fake.prompt = "  Garden "
    tl.newProject()
    eq(fake.pages["Areas/Garden"],
      "---\ntags: project\nstatus: active\n---\n\n${throughline.board()}\n\n## Tasks\n\n## Updates\n")
    eq(fake.current, "Areas/Garden")
  end)

  test("New project refuses names with / | [ or ], and existing pages", function()
    for _, name in ipairs({ "Office/move", "a|b", "[x]", "", "   " }) do
      fake.prompt = name
      tl.newProject()
    end
    fake.pages["Projects/Website"] = "kept\n"
    fake.prompt = "Website"
    tl.newProject()
    eq(fake.pages, { ["Projects/Website"] = "kept\n" })
    eq(#fake.notes, 6)
  end)

  test("a folder setting collapses repeated slashes; / alone means the default (#45)", function()
    fake.config["throughline.projectFolder"] = "Work//"
    eq(tl.projectFolder(), "Work/")
    fake.config["throughline.projectFolder"] = "a//b///"
    eq(tl.projectFolder(), "a/b/")
    fake.config["throughline.projectFolder"] = " / "
    eq(tl.projectFolder(), "Projects/")
    fake.config["throughline.projectFolder"] = "//"
    eq(tl.projectFolder(), "Projects/")
  end)

  test("New project refuses names SilverBullet cannot store, saying why (#45)", function()
    local bad = {
      [".hidden"] = "A project name cannot start with .",
      ["."] = "A project name cannot start with .",
      ["#x"] = "A project name cannot contain / | [ ] # @ $ < or >",
      ["x#y"] = "A project name cannot contain / | [ ] # @ $ < or >",
      ["@x"] = "A project name cannot contain / | [ ] # @ $ < or >",
      ["x$y"] = "A project name cannot contain / | [ ] # @ $ < or >",
      ["x<y>"] = "A project name cannot contain / | [ ] # @ $ < or >",
      ["x.md"] = "A project name cannot end in an extension such as .md",
      ["notes.txt"] = "A project name cannot end in an extension such as .md",
    }
    for name, msg in pairs(bad) do
      fake.notes = {}
      fake.prompt = name
      tl.newProject()
      eq(fake.notes, { { msg = msg, kind = "error" } }, name)
    end
    eq(fake.pages, {})
  end)

  test("New project still takes dots, carets and colons inside a name (#45)", function()
    for _, name in ipairs({ "Dr. Who", "v1.2 draft", "^x", "Q3: plan", "x." }) do
      fake.prompt = name
      tl.newProject()
      eq(fake.pages["Projects/" .. name] ~= nil, true, name)
    end
  end)
end
