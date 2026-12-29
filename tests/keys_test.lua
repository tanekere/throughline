-- Keys pressed with the focus in a widget (#65), or with no focus while a card
-- is drawn again (#74).
return function(t)
  local tl, eq, test = t.tl, t.eq, t.test

  -- `fn` with a clock that the test sets, and a page body that keeps what is
  -- sent to it; `taken`: SilverBullet has a shortcut for it
  local function with(fn)
    local w = js.window
    local was = { document = w.document, performance = w.performance, event = w.KeyboardEvent, new = js.new }
    local now, sent, page = { s = 100 }, {}, { taken = true }
    page.body = { dispatchEvent = function(e) table.insert(sent, e.key); return not page.taken end }
    w.document, w.performance = page, { now = function() return now.s * 1000 end }
    js.new = function(_, _, init) return init end
    tl.keysHeld, tl.chordAt, tl.shortcutAt = nil, nil, nil
    local ok, err = pcall(fn, now, sent, page.body)
    w.document, w.performance, js.new = was.document, was.performance, was.new
    tl.keysHeld, tl.chordAt, tl.shortcutAt = nil, nil, nil
    if not ok then error(err, 0) end
  end

  local function key(k, target, mods)
    local e = { key = k, target = target, isTrusted = true, keyCode = 0 }
    for m in string.gmatch(mods or "", "%a+") do e[m .. "Key"] = true end
    e.preventDefault = function() e.stopped = true end
    e.stopPropagation = function() end
    return e
  end

  -- a control inside a widget; `tag` "input" for a field
  local function control(tag)
    return { closest = function() return true end, matches = function(sel) return sel == tag end }
  end

  test("a shortcut and the key after it work from a control in a widget", function()
    with(function(_, sent)
      local button = control("button")
      tl.passKey(key(".", button, "ctrl"))
      tl.passKey(key("z", button))
      eq(sent, { ".", "z" })
    end)
  end)

  test("the key after a shortcut is sent on from a date field", function()
    with(function(_, sent)
      local field = control("input")
      tl.passKey(key("z", field))
      tl.passKey(key(".", field, "ctrl"))
      tl.passKey(key("z", field))
      eq(sent, { ".", "z" })
    end)
  end)

  test("keys that edit the page are not sent on from a control", function()
    with(function(_, sent)
      local button = control("button")
      tl.passKey(key("z", button, "ctrl"))
      tl.passKey(key("Backspace", button))
      tl.passKey(key("x", button))
      eq(sent, {})
    end)
  end)

  test("while a card is drawn again, a key that goes to nothing is dropped", function()
    with(function(now, _, body)
      local function dropped(k, target, mods)
        local e = key(k, target or body, mods)
        tl.dropKey(e)
        return e.stopped == true
      end
      eq(dropped("Backspace"), false, "no card moved")
      tl.keysHeld = now.s
      for _, k in ipairs({ "Backspace", "Enter", "Delete", "Tab", " ", "x" }) do eq(dropped(k), true, k) end
      eq(dropped("Backspace", {}), false, "the editor has the focus")
      eq(dropped("Backspace", body, "ctrl"), true, "deletes a word")
      eq(dropped("Escape"), false)
      eq(dropped(".", body, "ctrl"), false, "a shortcut")
      eq(dropped("z"), false, "and the key after it")
      eq(dropped("z"), true)
      now.s = now.s + 3
      eq(dropped("Backspace"), false, "later")
    end)
  end)
end
