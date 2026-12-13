-- Smoke test: load an addon from its TOC against the fake client in wow.lua,
-- play through login, combat and every slash command, and fail on any Lua error.
--
-- lua smoke/run.lua <path/to/Addon.toc> [CLASS] [setup.lua]
--   CLASS     player class file name, e.g. DRUID (default WARRIOR)
--   setup.lua optional; runs after the fake client is installed and before the
--             addon loads. It gets the fake as `AddonCI` (see README) and can
--             replace any global, e.g. a tracking list or a talent API.

local say = print
local here = arg[0]:match("^(.*)[/\\]") or "."
local tocPath, class, setupPath = arg[1], arg[2] or "WARRIOR", arg[3]
if not tocPath then
  say("usage: lua smoke/run.lua <Addon.toc> [CLASS] [setup.lua]")
  os.exit(2)
end

local W = dofile(here .. "/wow.lua")
W.player.class = class

local root = tocPath:match("^(.*)[/\\]") or "."
local addonName = tocPath:match("([^/\\]+)%.toc$")
addonName = addonName:gsub("_%a+$", function(s)
  -- Flavor suffixes like Addon_Vanilla.toc load as "Addon"
  local f = s:lower()
  if f == "_vanilla" or f == "_classic" or f == "_mainline" or f == "_tbc" or f == "_wrath"
      or f == "_cata" or f == "_mists" then return "" end
  return s
end)

local function readFile(p)
  local f = io.open(p, "rb")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

-- TOC: file list and saved variable names
local toc = assert(readFile(tocPath), "can't read " .. tocPath)
local files, saved = {}, {}
for line in toc:gmatch("[^\r\n]+") do
  local sv = line:match("^##%s*SavedVariables[%w]*:%s*(.+)$")
  if sv then
    for name in sv:gmatch("[^,%s]+") do saved[#saved + 1] = name end
  elseif not line:match("^%s*#") and line:match("%S") then
    files[#files + 1] = (line:gsub("^%s+", ""):gsub("%s+$", ""):gsub("\\", "/"))
  end
end

-- Lua files, in load order (XML files contribute their <Script>/<Include> files)
local ns = {}
local loaded = {}
local function loadPath(rel)
  local full = root .. "/" .. rel
  if loaded[full] then return end
  loaded[full] = true
  if rel:lower():match("%.xml$") then
    local xml = readFile(full)
    if not xml then error("TOC lists a missing file: " .. rel, 0) end
    local dir = rel:match("^(.*)/") and (rel:match("^(.*)/") .. "/") or ""
    for tag, file in xml:gmatch("<%s*(%a+)%s+[^>]-file%s*=%s*\"([^\"]+)\"") do
      if tag == "Script" or tag == "Include" then loadPath(dir .. file:gsub("\\", "/")) end
    end
  elseif rel:lower():match("%.lua$") then
    local chunk, err = loadfile(full)
    if not chunk then error(err, 0) end
    chunk(addonName, ns)
  end
end

local steps = 0
local function step(what, fn)
  steps = steps + 1
  local ok, err = xpcall(fn, debug.traceback)
  if not ok then
    say(("FAIL [%s] %s\n%s"):format(class, what, err))
    if #W.printed > 0 then
      say("  addon chat so far:")
      for i = math.max(1, #W.printed - 10), #W.printed do say("    " .. W.printed[i]) end
    end
    os.exit(1)
  end
end

if setupPath then
  step("setup " .. setupPath, function() dofile(setupPath) end)
end

-- Saved variables start out nil on a fresh character, not as stubs.
for _, name in ipairs(saved) do W.noStub[name] = true end

step("load files", function() for _, f in ipairs(files) do loadPath(f) end end)

step("ADDON_LOADED", function()
  W.fire("ADDON_LOADED", addonName)
end)
step("PLAYER_LOGIN", function()
  W.loggedIn = true
  W.fire("PLAYER_LOGIN")
end)
step("PLAYER_ENTERING_WORLD", function()
  W.fire("PLAYER_ENTERING_WORLD", true, false)
  W.advance(30)
end)
step("zone change", function()
  W.fire("ZONE_CHANGED_NEW_AREA")
  W.fire("PLAYER_ENTERING_WORLD", false, false)
  W.advance(10)
end)
step("combat", function()
  W.player.combat = true
  W.fire("PLAYER_REGEN_DISABLED")
  W.advance(5)
  W.player.combat = false
  W.fire("PLAYER_REGEN_ENABLED")
  W.advance(10)
end)
step("options panels", function()
  for _, p in ipairs(W.panels) do
    local show = p.GetScript and p:GetScript("OnShow")
    if show then show(p) end
    if type(rawget(p, "refresh")) == "function" then p.refresh(p) end
  end
  W.advance(5)
end)

local cmds = {}
for key, fn in pairs(SlashCmdList) do
  if type(fn) == "function" then cmds[#cmds + 1] = key end
end
table.sort(cmds)
for _, key in ipairs(cmds) do
  for _, msg in ipairs({ "", "help", "nosuchcommand" }) do
    step(("/%s %q"):format(key:lower(), msg), function()
      SlashCmdList[key](msg, W.newFrame("EditBox"))
      W.advance(5)
    end)
  end
end

if W.afterSmoke then step("setup afterSmoke", W.afterSmoke) end

step("PLAYER_LOGOUT", function() W.fire("PLAYER_LOGOUT") end)

say(("ok   [%s] %s: %d files, %d slash commands, %d steps")
  :format(class, addonName, #files, #cmds, steps))
