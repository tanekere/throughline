# Unit tests

```
luajit tests/run.lua          # or lua5.4 tests/run.lua
luajit tests/run.lua blocks   # only the files whose name contains "blocks"
```

`run.lua` loads `throughline.lua` (the generated copy of the `space-lua`
block, so run `python3 scripts/extract-lua.py` first) with stand-ins for the
SilverBullet globals from `fake_sb.lua`, then runs each `*_test.lua` file
listed in it. A new test file has to be added to that list.

Tests reach the code in two ways:

- **Public functions** on `throughline`, such as `tl.plainText`,
  `tl.setTaskAttr` or `tl.deleteTaskPage`. Those that read and write pages
  run against the fake's in-memory space (`fake.pages`), and a test checks
  the whole page text afterwards.
- **Local helpers** through `throughline._test`, a table at the end of the
  code that lists them. A helper a test needs goes there.

`fake_sb.lua` says what it fakes. Two things there differ from
SilverBullet on purpose: `query[[...]]` is Space Lua query syntax, which
plain Lua reads as a call with the query text, so the fake answers by the
text; and `js.window.CSS.escape` is written out from the CSS spec for ASCII.

## Space Lua is not LuaJIT

In SilverBullet strings are JavaScript strings: `#` counts UTF-16 units, the
same units as editor positions, so `#"ä"` is 1 there and 2 here, and `#"😀"`
is 2 there and 4 here. Keep test text ASCII, where the two agree, or a test
can pass here and the code still be wrong in SilverBullet, or the other way
round. Patterns follow Lua 5.4 in both.

LuaJIT has `unpack` but no `table.unpack`; the fake adds it.

## Browser smoke test

`dev/smoke.mjs` checks the widgets in a real SilverBullet; see Development in
the main README.
