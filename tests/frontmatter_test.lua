-- frontmatterSet(text, key, value), the edit behind setting a project's
-- status (#6). Whole-text expectations: every byte of the result matters.
return function(t)
  local fn, eq, test = t.fn, t.eq, t.test

  local cases = {
    { "no frontmatter",
      "# Title\nbody\n",
      "---\nstatus: done\n---\n# Title\nbody\n" },
    { "empty text",
      "",
      "---\nstatus: done\n---\n" },
    { "empty frontmatter",
      "---\n---\n# Title\n",
      "---\nstatus: done\n---\n# Title\n" },
    { "empty frontmatter, fence ends the file",
      "---\n---",
      "---\nstatus: done\n---" },
    { "closing fence ends the file, key missing",
      "---\ntags: project\n---",
      "---\ntags: project\nstatus: done\n---" },
    { "closing fence ends the file, key present",
      "---\nstatus: active\n---",
      "---\nstatus: done\n---" },
    { "existing status replaced, others kept",
      "---\ntags: project\nstatus: active\nowner: me\n---\nbody\n",
      "---\ntags: project\nstatus: done\nowner: me\n---\nbody\n" },
    { "quoted status value",
      "---\nstatus: \"in progress\"\n---\nbody\n",
      "---\nstatus: done\n---\nbody\n" },
    { "space before the colon",
      "---\nstatus : active\n---\n",
      "---\nstatus: done\n---\n" },
    { "indented status is a nested key, left alone",
      "---\nmeta:\n  status: x\n---\nbody\n",
      "---\nmeta:\n  status: x\nstatus: done\n---\nbody\n" },
    { "key that only starts with status is not status",
      "---\nstatusNote: hi\n---\n",
      "---\nstatusNote: hi\nstatus: done\n---\n" },
    { "status as a block list is replaced whole",
      "---\nstatus:\n  - a\n  - b\ntags: project\n---\n",
      "---\nstatus: done\ntags: project\n---\n" },
    { "only the first status is replaced",
      "---\nstatus: a\n---\nstatus: b\n",
      "---\nstatus: done\n---\nstatus: b\n" },
    { "a --- later in the body is not the closing fence of a missing block",
      "# Title\n---\nmore\n",
      "---\nstatus: done\n---\n# Title\n---\nmore\n" },
    { "CRLF frontmatter, key present",
      "---\r\ntags: project\r\nstatus: active\r\n---\r\nbody\r\n",
      "---\r\ntags: project\r\nstatus: done\r\n---\r\nbody\r\n" },
    { "CRLF frontmatter, key missing",
      "---\r\ntags: project\r\n---\r\nbody\r\n",
      "---\r\ntags: project\r\nstatus: done\r\n---\r\nbody\r\n" },
    { "unclosed fence is not frontmatter",
      "---\nno close\n",
      "---\nstatus: done\n---\n---\nno close\n" },
  }

  for _, c in ipairs(cases) do
    test(c[1], function() eq(fn.frontmatterSet(c[2], "status", "done"), c[3]) end)
  end

  test("a key with pattern characters is matched literally", function()
    eq(fn.frontmatterSet("---\na.b: 1\naxb: 2\n---\n", "a.b", "3"), "---\na.b: 3\naxb: 2\n---\n")
  end)

  -- tl.setProjectStatus, on a page in the fake space
  local tl, fake = t.tl, t.fake

  test("setting a status returns the one it had, false for none", function()
    fake.pages["Projects/W"] = "---\ntags: project\nstatus: active\n---\nbody\n"
    eq(tl.setProjectStatus("Projects/W", "paused"), "active")
    eq(fake.pages["Projects/W"], "---\ntags: project\nstatus: paused\n---\nbody\n")
    fake.pages["Projects/V"] = "---\ntags: project\n---\nbody\n"
    eq(tl.setProjectStatus("Projects/V", "done"), false)
    eq(fake.pages["Projects/V"], "---\ntags: project\nstatus: done\n---\nbody\n")
  end)

  test("an Undo puts the old status back, or takes the key out again", function()
    fake.pages["Projects/V"] = "---\ntags: project\nstatus: done\nowner: me\n---\nbody\n"
    eq(tl.setProjectStatus("Projects/V", nil, "done"), "done")
    eq(fake.pages["Projects/V"], "---\ntags: project\nowner: me\n---\nbody\n")
  end)

  test("an Undo writes nothing once the status changed again", function()
    fake.pages["Projects/W"] = "---\nstatus: idea\n---\n"
    local old, why = tl.setProjectStatus("Projects/W", "active", "paused")
    eq(old, nil)
    eq(type(why), "string")
    eq(fake.pages["Projects/W"], "---\nstatus: idea\n---\n")
  end)

  test("a value that is not plain words is quoted, and read back", function()
    fake.pages["Projects/W"] = "---\nstatus: active # until May\n---\n"
    eq(tl.setProjectStatus("Projects/W", "waiting: legal"), "active")
    eq(fake.pages["Projects/W"], "---\nstatus: \"waiting: legal\" # until May\n---\n")
    eq(tl.setProjectStatus("Projects/W", "active", "waiting: legal"), "waiting: legal")
    eq(fake.pages["Projects/W"], "---\nstatus: active # until May\n---\n")
  end)

  test("a list at the margin, blank lines and a quoted key belong to the value", function()
    eq(fn.frontmatterSet("---\nstatus:\n- a\n- x\ntags: project\n---\n", "status", "done"), "---\nstatus: done\ntags: project\n---\n")
    eq(fn.frontmatterSet("---\nstatus: >\n  a\n\n  x\nk: 1\n---\n", "status", "done"), "---\nstatus: done\nk: 1\n---\n")
    eq(fn.frontmatterSet("---\n\"status\": a\ntags: project\n---\n", "status", "done"), "---\nstatus: done\ntags: project\n---\n")
  end)

  test("frontmatter in braces is refused", function()
    fake.pages["Projects/W"] = "---\n{tags: project, status: active}\n---\n"
    eq(tl.setProjectStatus("Projects/W", "done"), nil)
    eq(fake.pages["Projects/W"], "---\n{tags: project, status: active}\n---\n")
  end)

  test("Undo of a status puts its lines back as they were", function()
    for _, was in ipairs({ "status: 'it''s' # c\n", "status: \"a \\\"b\\\" \\\\ c\"\n", "status:\n- a\n- b\n", "status: >\n  a\n\n  b\n", "status:\n" }) do
      local before = "---\ntags: project\n" .. was .. "---\nbody\n"
      fake.pages["Projects/W"] = before
      local old, edit = tl.setProjectStatus("Projects/W", "paused")
      eq(tl.undoProjectStatus("Projects/W", old, "paused", edit), true)
      eq(fake.pages["Projects/W"], before)
    end
    fake.pages["Projects/W"] = "---\ntags: project\n---\n"
    local old, edit = tl.setProjectStatus("Projects/W", "paused")
    eq(tl.undoProjectStatus("Projects/W", old, "paused", edit), true)
    eq(fake.pages["Projects/W"], "---\ntags: project\n---\n")
  end)

  test("quotes in a quoted status are read, and odd numbers are quoted", function()
    fake.pages["Projects/W"] = "---\nstatus: 'it''s'\n---\n"
    eq((tl.setProjectStatus("Projects/W", "a\"b\\c")), "it's")
    eq((tl.setProjectStatus("Projects/W", "0x1F")), "a\"b\\c")
    eq(fake.pages["Projects/W"], "---\nstatus: \"0x1F\"\n---\n")
    tl.setProjectStatus("Projects/W", "1e3")
    eq(fake.pages["Projects/W"], "---\nstatus: \"1e3\"\n---\n")
    tl.setProjectStatus("Projects/W", "42")
    eq(fake.pages["Projects/W"], "---\nstatus: 42\n---\n")
  end)
end
