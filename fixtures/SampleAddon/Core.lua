-- Fixture for addon-ci's self-test: touches the parts of the fake client most addons use.
local ADDON, ns = ...
assert(ADDON == "SampleAddon", "addon name")
assert(SampleLib and SampleLib.version == 1, "Libs/embeds.xml was not loaded")

local db
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" and arg1 == ADDON then
    assert(SampleAddonDB == nil, "saved variables should start nil")
    SampleAddonDB = SampleAddonDB or { count = 0 }
    db = SampleAddonDB
  elseif event == "PLAYER_ENTERING_WORLD" then
    local _, class = UnitClass("player")
    C_Timer.After(1, function() db.count = db.count + 1; ns.class = class end)
  end
end)

local panel = CreateFrame("Frame")
panel:SetScript("OnShow", function(self)
  local cb = CreateFrame("CheckButton", nil, self, "UICheckButtonTemplate")
  cb:SetChecked(true)
  cb.Text:SetText("Option")
end)
local cat = Settings.RegisterCanvasLayoutCategory(panel, "SampleAddon")
Settings.RegisterAddOnCategory(cat)

SLASH_SAMPLEADDON1 = "/sample"
SlashCmdList.SAMPLEADDON = function(msg)
  if msg == "" then Settings.OpenToCategory(cat:GetID()); return end
  print("SampleAddon: " .. msg .. " (" .. db.count .. ")")
end
