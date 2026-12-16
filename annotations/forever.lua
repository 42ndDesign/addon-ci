---@meta _
-- Type stubs for the WoW Forever client, used by LuaLS alongside Ketho's WoW API annotations
-- (scripts/setup-tools.sh). Those annotations follow the retail client, so they leave out the
-- classic-era API and constants that Forever still has. Declare them here, once for every addon,
-- when an addon starts using one: an addon's own .luarc.json "diagnostics.globals" is only for
-- other addons' globals (Auctionator, TSM_API, ...).
--
-- Signatures follow the classic client. Most of these calls are feature-detected in the addons
-- (`if GetSpellInfo then`), which is still the right habit: Forever's API is not fully known.

-- Add-ons -------------------------------------------------------------------------------------

---@param addon string|number
---@param field string
---@return string?
function GetAddOnMetadata(addon, field) end

-- Bags ----------------------------------------------------------------------------------------

---@param bag number
---@return number numSlots
function GetContainerNumSlots(bag) end

---@param bag number
---@return number numFreeSlots
---@return number bagType
function GetContainerNumFreeSlots(bag) end

---@param bag number
---@param slot number
function PickupContainerItem(bag, slot) end

---@param bag number
---@param slot number
---@param count number
function SplitContainerItem(bag, slot, count) end

---@type number
NUM_BANKBAGSLOTS = 7

-- Skills and talents --------------------------------------------------------------------------

---@return number
function GetNumSkillLines() end

---@param index number
---@return string skillName
---@return boolean isHeader
---@return boolean isExpanded
---@return number skillRank
---@return number numTempPoints
---@return number skillModifier
---@return number skillMaxRank
---@return boolean isAbandonable
---@return number stepCost
---@return number rankCost
---@return number minLevel
---@return number skillCostType
---@return string skillDescription
function GetSkillLineInfo(index) end

---@param isInspect? boolean
---@return number
function GetNumTalentTabs(isInspect) end

---@param tabIndex number
---@param isInspect? boolean
---@return any ...
function GetTalentTabInfo(tabIndex, isInspect) end

---@param tabIndex number
---@param isInspect? boolean
---@return number
function GetNumTalents(tabIndex, isInspect) end

-- Spells --------------------------------------------------------------------------------------

---@param spell number|string
---@return string? name
---@return string? rank
---@return number? icon
---@return number? castTime
---@return number? minRange
---@return number? maxRange
---@return number? spellID
---@return number? originalIcon
function GetSpellInfo(spell) end

---@param spell number|string
---@return number? icon
function GetSpellTexture(spell) end

-- Minimap tracking ----------------------------------------------------------------------------

---@return number
function GetNumTrackingTypes() end

---@param index number
---@return string name
---@return number texture
---@return boolean active
---@return string category
---@return number nested
function GetTrackingInfo(index) end

---@param index number
---@param enabled boolean
function SetTracking(index, enabled) end

-- Interface options (pre-Settings) ------------------------------------------------------------

---@param panel Frame
function InterfaceOptions_AddCategory(panel) end

---@param panel Frame|string
function InterfaceOptionsFrame_OpenToCategory(panel) end

-- Frames and strings --------------------------------------------------------------------------

---@type Frame?
TradeSkillFrame = nil

---@type string
CHARACTERNAME_SURNAME_SEPARATOR = " "

---@type string
ITEM_CONJURED = "Conjured Item"

---@type string
YES = "Yes"

---@type string
NO = "No"

---@type number
LE_PARTY_CATEGORY_HOME = 1

---@type number
LE_PARTY_CATEGORY_INSTANCE = 2

-- Classic bag indexes, gone from retail's Enum.BagIndex.
Enum.BagIndex.Bank = -1
Enum.BagIndex.Reagentbank = -3
