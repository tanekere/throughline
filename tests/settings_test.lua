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

  test("New project writes the page under the project folder", function()
    fake.config["throughline.projectFolder"] = "Areas"
    fake.prompt = "  Garden "
    tl.newProject()
    eq(fake.pages["Areas/Garden"],
      "---\ntags: project\nstatus: active\n---\n${throughline.board()}\n\n## Tasks\n\n## Updates\n")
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
end
