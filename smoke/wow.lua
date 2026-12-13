-- A generic fake of the WoW client for smoke tests: enough to load an addon's
-- files and fire its events without a real game.
--
-- Anything not faked here is a "stub": a value you can call (returns nil), index
-- (capitalized keys give more stubs, lowercase keys give nil), concatenate and do
-- arithmetic with. That keeps the smoke test about the addon's own bugs, not gaps
-- in the fake. Typos in API names are luacheck's job, not this file's.

local W = {}
_G.AddonCI = W

---------------------------------------------------------------------------
-- Stubs
---------------------------------------------------------------------------
local Stub = {}
local stubName = setmetatable({}, { __mode = "k" })

local function isMethodName(k)
  return type(k) == "string" and k:match("^[%u_]") ~= nil
end

local function newStub(name)
  local s = setmetatable({}, Stub)
  stubName[s] = name
  return s
end
W.newStub = newStub

Stub.__index = function(self, k)
  if not isMethodName(k) then return nil end
  local s = newStub((stubName[self] or "?") .. "." .. k)
  rawset(self, k, s)
  return s
end
Stub.__call = function() return nil end
Stub.__tostring = function(self) return stubName[self] or "stub" end
Stub.__concat = function(a, b) return tostring(a) .. tostring(b) end
local function zero() return 0 end
Stub.__add, Stub.__sub, Stub.__mul, Stub.__div, Stub.__mod, Stub.__unm, Stub.__pow =
  zero, zero, zero, zero, zero, zero, zero
Stub.__len = zero

-- Unknown CamelCase globals (API functions, C_ namespaces) are stubs. Unknown
-- ALL_CAPS globals are nil: constants and optional addons' globals are usually
-- tested with `X or fallback` / `if X then`, and in the real client a missing
-- one is nil. Names in W.noStub are nil too (saved variables, libraries the
-- addon embeds, optional addons a setup leaves out).
W.noStub = { LibStub = true }
setmetatable(_G, {
  __index = function(t, k)
    if not isMethodName(k) or W.noStub[k] then return nil end
    if k:match("^[%u%d_]+$") then return nil end
    local s = newStub(k)
    rawset(t, k, s)
    return s
  end,
})

---------------------------------------------------------------------------
-- Clock and timers
---------------------------------------------------------------------------
local now, timers, seq = 1000, {}, 0
W.time = function() return now end

local function addTimer(at, fn, ticker)
  seq = seq + 1
  timers[#timers + 1] = { at = at, seq = seq, fn = fn, ticker = ticker }
end

local function newTimerHandle()
  local h = { cancelled = false }
  function h:Cancel() self.cancelled = true end
  function h:IsCancelled() return self.cancelled end
  return h
end

-- Run every timer due within `sec` seconds, in time order. Tickers repeat until
-- cancelled or out of iterations, so a window always ends.
function W.advance(sec)
  local stop = now + sec
  local guard = 0
  while true do
    local best
    for i, t in ipairs(timers) do
      if t.at <= stop and (not best or t.at < timers[best].at
          or (t.at == timers[best].at and t.seq < timers[best].seq)) then
        best = i
      end
    end
    if not best then break end
    guard = guard + 1
    if guard > 100000 then error("timers never settle (a 0-second ticker?)") end
    local t = table.remove(timers, best)
    if t.at > now then now = t.at end
    local tk = t.ticker
    if not (tk and tk.handle.cancelled) then
      if tk then
        tk.left = tk.left and (tk.left - 1)
        t.fn(tk.handle)
        if not tk.handle.cancelled and (tk.left == nil or tk.left > 0) then
          addTimer(now + math.max(tk.every, 0.01), t.fn, tk)
        end
      else
        t.fn()
      end
    end
  end
  now = stop
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local frames = {}
local Frame = {}
local FrameMT = {}
FrameMT.__index = function(self, k)
  local m = Frame[k]
  if m ~= nil then return m end
  return Stub.__index(self, k)
end
FrameMT.__tostring = function(self) return "Frame " .. tostring(rawget(self, "_name")) end
FrameMT.__concat = Stub.__concat

function W.newFrame(kind, name, parent)
  local f = setmetatable({ _kind = kind or "Frame", _name = name, _parent = parent,
    _scripts = {}, _events = {}, _shown = true, _text = "" }, FrameMT)
  stubName[f] = "Frame:" .. tostring(name)
  frames[#frames + 1] = f
  if type(name) == "string" then
    if parent and name:find("$parent", 1, true) then
      name = name:gsub("%$parent", tostring(rawget(parent, "_name") or ""))
    end
    rawset(_G, name, f)
  end
  return f
end

local function create(self, kind) return function(_, name) return W.newFrame(kind, name, self) end end
setmetatable(Frame, { __index = function(_, k)
  if type(k) == "string" and k:sub(1, 6) == "Create" then
    return function(self, name) return create(self, k:sub(7))(self, name) end
  end
end })

function Frame:SetScript(k, fn) self._scripts[k] = fn end
function Frame:GetScript(k) return self._scripts[k] end
function Frame:HasScript() return true end
function Frame:HookScript(k, fn)
  local old = self._scripts[k]
  self._scripts[k] = old and function(...) old(...); return fn(...) end or fn
end
function Frame:RegisterEvent(e) self._events[e] = true end
function Frame:RegisterUnitEvent(e) self._events[e] = true end
function Frame:UnregisterEvent(e) self._events[e] = nil end
function Frame:UnregisterAllEvents() self._events = {} end
function Frame:RegisterAllEvents() self._all = true end
function Frame:IsEventRegistered(e) return self._events[e] == true end
function Frame:Show() self._shown = true end
function Frame:Hide() self._shown = false end
function Frame:SetShown(v) self._shown = v and true or false end
function Frame:IsShown() return self._shown end
function Frame:IsVisible() return false end
function Frame:SetChecked(v) self._checked = v and true or false end
function Frame:GetChecked() return self._checked end
function Frame:SetText(t) self._text = t end
function Frame:SetFormattedText(fmt, ...) self._text = fmt:format(...) end
function Frame:GetText() return self._text end
function Frame:SetValue(v) self._value = v end
function Frame:GetValue() return self._value or 0 end
function Frame:GetMinMaxValues() return 0, 1 end
function Frame:GetName() return self._name end
function Frame:GetParent() return self._parent end
function Frame:GetObjectType() return self._kind end
function Frame:IsObjectType(k) return self._kind == k end
function Frame:GetWidth() return 100 end
function Frame:GetHeight() return 20 end
function Frame:GetSize() return 100, 20 end
function Frame:GetScale() return 1 end
function Frame:GetEffectiveScale() return 1 end
function Frame:GetAlpha() return 1 end
function Frame:GetLeft() return 0 end
function Frame:GetRight() return 100 end
function Frame:GetTop() return 20 end
function Frame:GetBottom() return 0 end
function Frame:GetCenter() return 50, 10 end
function Frame:GetNumPoints() return 1 end
function Frame:GetPoint() return "CENTER", UIParent, "CENTER", 0, 0 end
function Frame:GetID() return self._id or 0 end
function Frame:SetID(id) self._id = id end
function Frame:GetFrameLevel() return 1 end
function Frame:GetStringWidth() return 50 end
function Frame:GetStringHeight() return 12 end
function Frame:GetNumChildren() return 0 end
function Frame:GetChildren() end
function Frame:GetRegions() end
function Frame:IsMouseOver() return false end
function Frame:IsPlaying() return false end
function Frame:GetVerticalScroll() return 0 end
function Frame:GetVerticalScrollRange() return 0 end
function Frame:GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
function Frame:GetTexture() return nil end

function W.fire(event, ...)
  local list = {}
  for _, f in ipairs(frames) do list[#list + 1] = f end
  for _, f in ipairs(list) do
    if (f._events[event] or f._all) and f._scripts.OnEvent then
      f._scripts.OnEvent(f, event, ...)
    end
  end
end

---------------------------------------------------------------------------
-- Player and game state (change it in a smoke setup file)
---------------------------------------------------------------------------
W.player = {
  name = "Tester", realm = "Forever", class = "WARRIOR", race = "Human", raceFile = "Human",
  level = 60, faction = "Alliance", combat = false, money = 12345,
}
local CLASS_ID = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5,
  SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
local function title(s) return s:sub(1, 1) .. s:sub(2):lower() end

local function isPlayer(u) return u == "player" end

---------------------------------------------------------------------------
-- Globals
---------------------------------------------------------------------------
local G = _G
-- WoW's Lua helpers
G.strsplit = function(sep, s, limit)
  local out, start = {}, 1
  while true do
    if limit and #out == limit - 1 then out[#out + 1] = s:sub(start); break end
    local i, j = s:find(sep, start, true)
    if not i then out[#out + 1] = s:sub(start); break end
    out[#out + 1] = s:sub(start, i - 1)
    start = j + 1
  end
  return unpack(out)
end
G.strtrim = function(s, chars)
  chars = chars and ("[" .. chars:gsub("%p", "%%%0") .. "]") or "%s"
  return (s:gsub("^" .. chars .. "+", ""):gsub(chars .. "+$", ""))
end
G.strjoin = function(sep, ...) return table.concat({ ... }, sep) end
G.strconcat = function(...) return table.concat({ ... }) end
G.strlen, G.strsub, G.strfind, G.strmatch = string.len, string.sub, string.find, string.match
G.strlower, G.strupper, G.strrep, G.strbyte, G.strchar = string.lower, string.upper, string.rep, string.byte, string.char
G.strrev, G.gmatch, G.gsub, G.format = string.reverse, string.gmatch, string.gsub, string.format
G.tinsert, G.tremove, G.sort, G.tconcat = table.insert, table.remove, table.sort, table.concat
G.floor, G.ceil, G.abs, G.min, G.max = math.floor, math.ceil, math.abs, math.min, math.max
G.sqrt, G.random, G.mod, G.fmod = math.sqrt, math.random, math.fmod, math.fmod
G.getn = function(t) return #t end
G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
G.tContains = function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
G.tInvert = function(t) local o = {} for k, v in pairs(t) do o[v] = k end return o end
G.CopyTable = function(t)
  local function copy(x) if type(x) ~= "table" then return x end
    local o = {} for k, v in pairs(x) do o[k] = copy(v) end return o end
  return copy(t)
end
G.Mixin = function(o, ...) for _, m in ipairs({ ... }) do for k, v in pairs(m) do o[k] = v end end return o end
G.CreateFromMixins = function(...) return G.Mixin({}, ...) end
G.tostringall = function(...)
  local t = { ... } for i = 1, select("#", ...) do t[i] = tostring(t[i]) end return unpack(t, 1, select("#", ...))
end
G.bit = G.bit or {
  band = function(a, b) local r, m = 0, 1 while a > 0 and b > 0 do
    if a % 2 == 1 and b % 2 == 1 then r = r + m end a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2 end return r end,
  bor = function(a, b) local r, m = 0, 1 while a > 0 or b > 0 do
    if a % 2 == 1 or b % 2 == 1 then r = r + m end a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2 end return r end,
  lshift = function(a, n) return a * 2 ^ n end,
  rshift = function(a, n) return math.floor(a / 2 ^ n) end,
}
G.debugstack = function() return "" end
G.debugprofilestop = function() return now * 1000 end
G.issecretvalue = nil

local printed = {}
W.printed = printed
G.print = function(...) printed[#printed + 1] = table.concat({ G.tostringall(...) }, " ") end
local errorHandler = function(e) error(e, 0) end
G.geterrorhandler = function() return errorHandler end
G.seterrorhandler = function(fn) errorHandler = fn end
G.securecall = function(fn, ...) if type(fn) == "string" then fn = G[fn] end return fn(...) end
G.hooksecurefunc = function(a, b, c)
  local t, name, fn = G, a, b
  if type(a) == "table" then t, name, fn = a, b, c end
  local old = t[name]
  t[name] = function(...) local r = { old(...) } fn(...) return unpack(r) end
end
G.issecure = function() return false end
G.InCombatLockdown = function() return W.player.combat end

-- Time
G.GetTime = function() return now end
G.GetServerTime = function() return 1765000000 + math.floor(now) end
G.time = G.time or os.time
G.date = G.date or os.date
G.C_Timer = {
  After = function(d, fn) addTimer(now + (d or 0), fn) end,
  NewTimer = function(d, fn)
    local h = newTimerHandle()
    addTimer(now + (d or 0), function() if not h.cancelled then fn(h) end end)
    return h
  end,
  NewTicker = function(d, fn, n)
    local h = newTimerHandle()
    addTimer(now + math.max(d or 0, 0.01), fn, { handle = h, every = d or 0, left = n })
    return h
  end,
}

-- Client and player
G.GetLocale = function() return "enUS" end
G.GetBuildInfo = function() return "1.60.1", "1", "Dec 1 2026", 16001 end
G.GetRealmName = function() return W.player.realm end
G.GetNormalizedRealmName = function() return W.player.realm end
G.UnitName = function(u) if isPlayer(u) then return W.player.name, nil end end
G.UnitFullName = function(u) if isPlayer(u) then return W.player.name, W.player.realm end end
G.UnitGUID = function(u) if isPlayer(u) then return "Player-1-00000001" end end
G.UnitClass = function(u)
  if not isPlayer(u) then return nil end
  local c = W.player.class
  return title(c), c, CLASS_ID[c]
end
G.UnitClassBase = function(u) if isPlayer(u) then return W.player.class, CLASS_ID[W.player.class] end end
G.UnitRace = function(u) if isPlayer(u) then return W.player.race, W.player.raceFile, 1 end end
G.UnitLevel = function(u) if isPlayer(u) then return W.player.level end return 0 end
G.UnitFactionGroup = function(u) if isPlayer(u) then return W.player.faction, W.player.faction end end
G.UnitExists = function(u) return isPlayer(u) end
G.UnitIsUnit = function(a, b) return a == b end
G.UnitIsPlayer = function(u) return isPlayer(u) end
G.UnitIsDeadOrGhost = function() return false end
G.UnitIsDead = function() return false end
G.UnitIsGhost = function() return false end
G.UnitAffectingCombat = function() return W.player.combat end
G.UnitHealth = function() return 100 end
G.UnitHealthMax = function() return 100 end
G.UnitPower = function() return 100 end
G.UnitPowerMax = function() return 100 end
G.UnitPowerType = function() return 0, "MANA" end
G.UnitOnTaxi = function() return false end
G.UnitCastingInfo = function() return nil end
G.UnitChannelInfo = function() return nil end
G.UnitBuff = function() return nil end
G.UnitDebuff = function() return nil end
G.UnitAura = function() return nil end
G.GetMoney = function() return W.player.money end
G.IsLoggedIn = function() return W.loggedIn == true end
G.IsInGroup = function() return false end
G.IsInRaid = function() return false end
G.GetNumGroupMembers = function() return 0 end
G.IsInInstance = function() return false, "none" end
G.IsResting = function() return false end
G.IsMounted = function() return false end
G.IsStealthed = function() return false end
G.IsFlying = function() return false end
G.IsShiftKeyDown = function() return false end
G.IsControlKeyDown = function() return false end
G.IsAltKeyDown = function() return false end
G.IsModifierKeyDown = function() return false end
G.GetShapeshiftForm = function() return 0 end
G.GetNumShapeshiftForms = function() return 0 end
G.GetSpellCooldown = function() return 0, 0, 1 end
G.GetSpellInfo = function(id) if id then return "Spell " .. tostring(id), nil, 136243 end end
G.GetItemInfo = function() return nil end
G.GetContainerNumSlots = function() return 0 end
G.GetNumSkillLines = function() return 0 end
G.GetNumTrackingTypes = function() return 0 end
G.GetCVar = function() return nil end
G.GetCVarBool = function() return false end
G.GetAddOnMetadata = function() return nil end

-- Frames and UI
G.CreateFrame = function(kind, name, parent) return W.newFrame(kind, name, parent) end
G.UIParent = W.newFrame("Frame", "UIParent")
G.WorldFrame = W.newFrame("Frame", "WorldFrame")
G.Minimap = W.newFrame("Minimap", "Minimap")
G.GameTooltip = W.newFrame("GameTooltip", "GameTooltip")
-- Chat frames: AddMessage goes to W.printed like print does
G.DEFAULT_CHAT_FRAME = W.newFrame("ScrollingMessageFrame", "ChatFrame1")
G.SELECTED_CHAT_FRAME = G.DEFAULT_CHAT_FRAME
G.UIErrorsFrame = W.newFrame("MessageFrame", "UIErrorsFrame")
for _, cf in ipairs({ G.DEFAULT_CHAT_FRAME, G.UIErrorsFrame }) do
  cf.AddMessage = function(_, msg) W.printed[#W.printed + 1] = tostring(msg) end
end
G.UISpecialFrames = {}
G.SlashCmdList = {}
G.StaticPopupDialogs = {}
G.CreateColor = function(r, g, b, a)
  return { r = r, g = g, b = b, a = a,
    GetRGB = function(c) return c.r, c.g, c.b end,
    GetRGBA = function(c) return c.r, c.g, c.b, c.a end,
    WrapTextInColorCode = function(_, s) return s end,
    GenerateHexColor = function() return "ffffffff" end }
end
G.RAID_CLASS_COLORS = {}
for c in pairs(CLASS_ID) do
  G.RAID_CLASS_COLORS[c] = G.CreateColor(1, 1, 1, 1)
  G.RAID_CLASS_COLORS[c].colorStr = "ffffffff"
end
G.NORMAL_FONT_COLOR = G.CreateColor(1, 0.82, 0, 1)
G.HIGHLIGHT_FONT_COLOR = G.CreateColor(1, 1, 1, 1)
G.RED_FONT_COLOR = G.CreateColor(1, 0.1, 0.1, 1)
G.GREEN_FONT_COLOR = G.CreateColor(0.1, 1, 0.1, 1)
G.GRAY_FONT_COLOR = G.CreateColor(0.5, 0.5, 0.5, 1)
-- Common constants (Classic-era values)
G.NUM_BAG_SLOTS = 4
G.NUM_BANKBAGSLOTS = 6
G.BACKPACK_CONTAINER = 0
G.BANK_CONTAINER = -1
G.ATTACHMENTS_MAX_SEND = 12
G.ATTACHMENTS_MAX_RECEIVE = 16
G.MAX_PLAYER_LEVEL = 60
G.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
G.ITEM_CONJURED = "Conjured Item"
G.CHARACTERNAME_SURNAME_SEPARATOR = " "
G.LE_PARTY_CATEGORY_HOME, G.LE_PARTY_CATEGORY_INSTANCE = 1, 2
G.SOUNDKIT = W.newStub("SOUNDKIT")
G.ITEM_QUALITY_COLORS = {}
for q = 0, 7 do G.ITEM_QUALITY_COLORS[q] = G.CreateColor(1, 1, 1, 1); G.ITEM_QUALITY_COLORS[q].hex = "|cffffffff" end

-- Settings panel: keep each registered panel so the smoke test can show it.
W.panels = {}
G.Settings = {
  RegisterCanvasLayoutCategory = function(frame, name)
    W.panels[#W.panels + 1] = frame
    local cat = W.newFrame("Category", nil)
    cat.name = name
    return cat
  end,
  RegisterCanvasLayoutSubcategory = function(_, frame, name)
    W.panels[#W.panels + 1] = frame
    local cat = W.newFrame("Category", nil)
    cat.name = name
    return cat
  end,
  RegisterVerticalLayoutCategory = function(name)
    local cat = W.newFrame("Category", nil)
    cat.name = name
    return cat, W.newStub("Layout")
  end,
  RegisterAddOnCategory = function() end,
  OpenToCategory = function() end,
}
G.InterfaceOptions_AddCategory = function(frame) W.panels[#W.panels + 1] = frame end

return W
