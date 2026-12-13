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
end
