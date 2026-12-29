-- A stand-in for the SilverBullet globals throughline.lua touches: enough to
-- load the file, and an in-memory space so the functions that read and write
-- pages can be tested through their own interface.
--
-- What it fakes:
--   config      define() records defaults; get() returns fake.config[key],
--               else the defined default, else the given default
--   space       pages live in fake.pages: name -> text
--   editor      the open page is fake.current (none by default); confirm()
--               answers fake.confirm, prompt() fake.prompt; notifications go
--               to fake.notes
--   query       query[[...]] in Space Lua is query syntax; plain Lua reads it
--               as a call with the query text. index.links() is computed from
--               fake.pages, and so is index.relations("mention"), filtered by
--               r.to == target, where target is the caller's local of that
--               name (plain Lua cannot see it otherwise); index.pages("project") lists the fake.pages whose
--               frontmatter has "tags: project"; index.pages() where _.partOf
--               lists fake.partOf: page name -> value; index.tasks() returns fake.tasks,
--               without those of another `tag` when the query asks for
--               tag == "task", and those with or without a parent as asked;
--               each time a copy, counted in fake.asked;
--               index.headers() returns the fake.headers that have a health;
--               index.tag "item" returns nothing
--   object      update() changes a task's state only, for an object
--               { page, ref = "page@pos", state } whose line at pos (0-based)
--               must be a task in that state, else "object moved"; through the
--               editor when the page is open. createPage(name, {}, body) writes
--               body, and fails when the page exists. Both can be made to fail
--               with fake.failWrites
--   os.time()   without an argument: fake.time
--   js.window   CSS.escape (the ASCII part of the CSS spec) and
--               performance.now();
--               setTimeout queues its function in fake.timers instead of
--               running it; everything else is a sink that accepts any
--               field access or call
--   clientStore get/set on fake.store
--   event       listen() keeps the listener, dispatch() runs those of that
--               name and returns what they return
--   sync        performSpaceSync() only counts its calls in fake.syncs
-- Everything else (dom, widget, event, command, ...) is the same sink.

local fake = {}

local sink
sink = setmetatable({ length = 0 }, { -- the length of an empty NodeList
  __index = function() return sink end,
  __call = function() return sink end,
})

-- CSS.escape from https://drafts.csswg.org/cssom/#serialize-an-identifier,
-- for ASCII; other bytes pass through unchanged.
local function cssEscape(s)
  s = tostring(s)
  local out = {}
  for i = 1, #s do
    local c = string.sub(s, i, i)
    local b = string.byte(c)
    if b == 0 then
      out[#out + 1] = "\239\191\189"
    elseif (b >= 1 and b <= 31) or b == 127
      or (i == 1 and c:match("%d"))
      or (i == 2 and c:match("%d") and string.sub(s, 1, 1) == "-") then
      out[#out + 1] = string.format("\\%x ", b)
    elseif i == 1 and c == "-" and #s == 1 then
      out[#out + 1] = "\\-"
    elseif b >= 128 or c == "-" or c == "_" or c:match("%w") then
      out[#out + 1] = c
    else
      out[#out + 1] = "\\" .. c
    end
  end
  return table.concat(out)
end

local defaults = {}

-- Clear the space, the settings and the notes between tests.
function fake.reset()
  fake.pages = {}
  fake.config = {}
  fake.tasks = {}
  fake.partOf = {}
  fake.headers = {}
  fake.current = nil
  fake.confirm = true
  fake.prompt = nil
  fake.pick = nil
  fake.picked = nil
  fake.notes = {}
  fake.deleted = {}
  fake.failWrites = nil
  fake.store = {}
  fake.timers = {}
  fake.syncs = 0
  fake.time = 1800000000
  local tl = rawget(_G, "throughline")
  if tl then
    tl.stateMap, tl.dueMap, tl.titleMap, tl.stateCache, tl.projectSet = nil, nil, nil, nil, nil
    tl.pending, tl.pendingDue = {}, {}
    tl.deleting = {}
    tl.lastUndo = nil
    -- a test puts what it wants in fake.tasks and says nothing: ask each time
    tl.known, tl.changedAt, tl.gonePages, tl.focusLast, tl.knownFor = {}, {}, {}, nil, 0
    tl.storedOk, tl.storedTries = nil, 0
  end
end

-- The index gives a copy each time.
function fake.copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = fake.copy(x) end
  return out
end

local function links()
  local out = {}
  for page, text in pairs(fake.pages) do
    for target in string.gmatch(text, "%[%[([^%]|]+)") do
      out[#out + 1] = { page = page, toPage = target }
    end
  end
  return out
end

-- index.relations("mention"): one row { page, to } per link, like links()
local function mentions(target)
  local out = {}
  for _, l in ipairs(links()) do
    if l.toPage == target then out[#out + 1] = { page = l.page, to = l.toPage } end
  end
  return out
end

-- The value of the local `name` in the function that called query().
local function callerLocal(name)
  local found, value, i = false, nil, 1
  while true do
    local k, v = debug.getlocal(3, i)
    if k == nil then break end
    if k == name then found, value = true, v end -- the last one is innermost
    i = i + 1
  end
  if not found then error("fake query: the caller has no local " .. name) end
  return value
end

function fake.install()
  fake.reset()
  table.unpack = table.unpack or unpack -- LuaJIT has only unpack
  local realTime = os.time
  os.time = function(t) if t then return realTime(t) end return fake.time end

  config = {
    defineCategory = function() end,
    define = function(key, spec) defaults[key] = spec.default end,
    get = function(key, default)
      local v = fake.config[key]
      if v ~= nil then return v end
      if defaults[key] ~= nil then return defaults[key] end
      return default
    end,
  }

  space = {
    readPage = function(name)
      local t = fake.pages[name]
      if t == nil then error("Not found: " .. name) end
      return t
    end,
    writePage = function(name, text)
      if fake.failWrites then error(fake.failWrites) end
      fake.pages[name] = text
    end,
    getPageMeta = function(name)
      if fake.pages[name] == nil then error("Not found: " .. name) end
      return { name = name }
    end,
    deletePage = function(name)
      fake.pages[name] = nil
      table.insert(fake.deleted, name)
    end,
  }

  editor = setmetatable({
    getCurrentPage = function() return fake.current end,
    getText = function() return fake.pages[fake.current] end,
    setText = function(text) fake.pages[fake.current] = text end,
    confirm = function(msg) fake.confirmed = msg; return fake.confirm end,
    prompt = function() return fake.prompt end,
    flashNotification = function(msg, kind) table.insert(fake.notes, { msg = msg, kind = kind }) end,
    navigate = function(page) fake.current = page end,
  }, { __index = sink })

  query = function(q)
    if string.find(q, "index.links()", 1, true) then return links() end
    if string.find(q, 'index.relations("mention") where r.to == target', 1, true) then
      return mentions(callerLocal("target"))
    end
    if string.find(q, "index.tasks()", 1, true) then
      local only = string.find(q, 'tag == "task"', 1, true)
      local top = string.find(q, "not _.parent", 1, true) or string.find(q, "not t.parent", 1, true)
      local on = string.find(q, "t.page == current", 1, true) and callerLocal("current")
      local nested = not top and string.find(q, "_.parent", 1, true)
      local timed = string.find(q, "_.time", 1, true)
      local set = string.find(q, "set[_.page] == true", 1, true) and callerLocal("set")
      fake.asked = (fake.asked or 0) + 1
      local out = {}
      for _, o in ipairs(fake.tasks) do
        if not (set and not set[o.page]) and not (on and on ~= o.page) and not (only and o.tag and o.tag ~= "task") and not (top and o.parent)
          and not (nested and not o.parent) and not (timed and not o.time) then
          out[#out + 1] = fake.copy(o)
        end
      end
      return out
    end
    if string.find(q, 'index.pages("project")', 1, true) then
      local out = {}
      for name, text in pairs(fake.pages) do
        if string.find(text, "^%-%-%-\n.-tags: project\n") then out[#out + 1] = { name = name } end
      end
      table.sort(out, function(a, b) return a.name < b.name end)
      return out
    end
    if string.find(q, "index.pages() where _.partOf", 1, true) then
      local out = {}
      for name, v in pairs(fake.partOf) do
        if v then out[#out + 1] = { tag = "page", name = name, partOf = v } end
      end
      return out
    end
    if string.find(q, "index.headers() where h.health", 1, true) then
      local out = {}
      for _, h in ipairs(fake.headers) do
        if h.health then out[#out + 1] = h end
      end
      return out
    end
    if string.find(q, 'index.tag "item"', 1, true) then return {} end
    error("fake query does not know: " .. q)
  end

  js = {
    window = setmetatable({
      CSS = { escape = cssEscape },
      performance = { now = function() return os.clock() * 1000 end },
      -- nothing is on screen
      document = setmetatable({ querySelectorAll = function() return { length = 0 } end }, { __index = sink }),
      setTimeout = function(fn, ms) table.insert(fake.timers, { fn = fn, ms = ms }) end,
    }, { __index = sink }),
    new = sink,
    tojs = function(v) return v end,
  }

  -- as SilverBullet keeps its index, for tl.stored; only the tasks. fake.noStore: kept
  -- in another way
  datastore = setmetatable({
    ["query"] = function(opts)
      local out, at = {}, opts.prefix
      local during = fake.during -- what happens while this is read, once
      fake.during = nil
      if during then during() end
      for _, o in ipairs(fake.tasks) do
        if at[1] == "ridx" and at[2] == o.page and at[3] == "task" and not fake.noStore then
          out[#out + 1] = { key = { "ridx", o.page, "task", tostring(o.pos) }, value = true }
        end
      end
      return out
    end,
    batchGet = function(keys)
      local out = {}
      for i, k in ipairs(keys) do
        for _, o in ipairs(fake.tasks) do
          if k[1] == "idx" and k[2] == "task" and k[3] == tostring(o.pos) and k[4] == o.page then out[i] = fake.copy(o) end
        end
      end
      return out
    end,
  }, { __index = sink })

  view = setmetatable({
    pick = function(spec)
      local rows = spec.source()
      fake.picked = rows
      for _, r in ipairs(rows) do
        if r.name == fake.pick then return r end
      end
      return nil
    end,
  }, { __index = sink })

  object = {
    update = function(obj, patch)
      if fake.failWrites then error(fake.failWrites) end
      local page = obj.page
      local text = page == fake.current and editor.getText() or space.readPage(page)
      local pos = tonumber(string.match(obj.ref, "@(%d+)$"))
      local head = string.sub(text, pos + 1)
      local state = string.match(head, "^[-*] %[([^%]]*)%]")
      local lineStart = pos == 0 or string.sub(text, pos, pos) == "\n"
        or string.match(string.sub(text, 1, pos), "\n[ \t]+$") ~= nil
      -- as SilverBullet: a task with a $anchor has no page@pos ref, a CRLF
      -- counts as one character, and an indented top-level task starts at
      -- its line's first character
      local line = string.match(head, "^[^\r\n]*")
      if string.find(line, "%s%$[%w_%-]+") or string.find(string.sub(text, 1, pos), "\r\n", 1, true)
        or string.find("\n" .. string.sub(text, 1, pos), "\n%w[^\n]*\n[ \t]+$") then
        lineStart = false
      end
      if not lineStart or state == nil or (obj.state ~= nil and state ~= obj.state) then
        error("object.update: object moved or was removed from " .. page .. ", query again")
      end
      local open = pos + string.find(head, "[", 1, true)
      local new = string.sub(text, 1, open) .. patch.state .. string.sub(text, open + #state + 1)
      if page == fake.current then editor.setText(new) else space.writePage(page, new) end
    end,
    createPage = function(name, attrs, body)
      if fake.failWrites then error(fake.failWrites) end
      assert(next(attrs) == nil, "the fake writes only pages without attributes")
      if fake.pages[name] ~= nil then error("object.createPage: " .. name .. " already exists") end
      fake.pages[name] = body
      return { page = name, ref = name }
    end,
  }

  -- sync.performSpaceSync(): nothing to sync in memory; counted
  sync = { performSpaceSync = function() fake.syncs = (fake.syncs or 0) + 1; return 0 end }

  clientStore = {
    get = function(key) return fake.store[key] end,
    set = function(key, value) fake.store[key] = value end,
  }

  local listeners = {}
  event = setmetatable({
    listen = function(spec) table.insert(listeners, spec) end,
    dispatch = function(name, data)
      local out = {}
      for _, l in ipairs(listeners) do
        local v = nil
        if l.name == name then v = l.run({ name = name, data = data }) end
        if v ~= nil then table.insert(out, v) end
      end
      return out
    end,
  }, { __index = sink })

  for _, name in ipairs({ "command", "slashCommand", "taskState",
                          "widget", "dom", "actionButton", "index" }) do
    _G[name] = sink
  end
end

return fake
