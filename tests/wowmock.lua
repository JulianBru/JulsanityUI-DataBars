--------------------------------------------------------------------------------
--  tests/wowmock.lua  -  A small stand-in for the WoW client, enough to load the
--  addon in plain Lua 5.1 and drive its options window.
--
--  Frames keep the state the addon reads back (size, shown, text, scripts,
--  children, scroll). Any other method is accepted and ignored, and its name is
--  recorded in MOCK.unknown so a test can see what was not modelled.
--------------------------------------------------------------------------------
MOCK = { unknown = {}, textures = {}, errors = {}, timers = {}, printed = {}, cursor = { 0, 0 } }

local Object = {}

local function noop() end

local function newObject(kind, name, parent)
    local o = {
        _kind_ = kind, _name = name, _shown = true, _w = 0, _h = 0, _scripts = {},
        _children = {}, _regions = {}, _alpha = 1, _scale = 1, _points = {},
        _text = "", _level = 1, _events = {},
    }
    setmetatable(o, Object)
    if parent then o:SetParent(parent) end
    if name then _G[name] = o end
    return o
end
MOCK.newObject = newObject

Object.__index = function(self, k)
    local m = rawget(Object, k)
    if m then return m end
    if type(k) == "string" and k:match("^[A-Z]") then
        MOCK.unknown[k] = (MOCK.unknown[k] or 0) + 1
        return noop
    end
    return nil
end

local function fire(self, script, ...)
    local fn = self._scripts[script]
    if fn then return fn(self, ...) end
end
MOCK.fire = fire

-- scripts ---------------------------------------------------------------------
function Object:SetScript(s, fn) self._scripts[s] = fn end
function Object:GetScript(s) return self._scripts[s] end
function Object:HookScript(s, fn)
    local old = self._scripts[s]
    self._scripts[s] = old and function(...) old(...); fn(...) end or fn
end
function Object:HasScript() return true end

-- visibility ------------------------------------------------------------------
function Object:Show() if not self._shown then self._shown = true; fire(self, "OnShow") end end
function Object:Hide() if self._shown then self._shown = false; fire(self, "OnHide") end end
function Object:SetShown(v) if v then self:Show() else self:Hide() end end
function Object:IsShown() return self._shown end
function Object:IsVisible()
    local o = self
    while o do
        if not o._shown then return false end
        o = o._parent
    end
    return true
end

-- hierarchy -------------------------------------------------------------------
function Object:SetParent(p)
    if self._parent and self._parent._children then
        for i, c in ipairs(self._parent._children) do
            if c == self then table.remove(self._parent._children, i); break end
        end
    end
    self._parent = p
    if p and p._children and (self._kind_ ~= "Texture" and self._kind_ ~= "FontString" and self._kind_ ~= "MaskTexture") then
        table.insert(p._children, self)
    end
end
function Object:GetParent() return self._parent end
function Object:GetChildren() return unpack(self._children) end
function Object:GetRegions() return unpack(self._regions) end
function Object:GetName() return self._name end
function Object:GetObjectType() return self._kind_ end
function Object:IsObjectType(t) return self._kind_ == t end

-- geometry --------------------------------------------------------------------
function Object:SetSize(w, h) self._w, self._h = w or 0, h or 0; fire(self, "OnSizeChanged", self._w, self._h) end
function Object:SetWidth(w) self._w = w or 0 end
function Object:SetHeight(h) self._h = h or 0 end
function Object:GetWidth() return self._w end
function Object:GetHeight() return self._h end
function Object:GetSize() return self._w, self._h end
function Object:SetPoint(...) table.insert(self._points, { ... }) end
function Object:ClearAllPoints() self._points = {} end
function Object:SetAllPoints() end
function Object:GetNumPoints() return #self._points end
function Object:GetPoint(i) local p = self._points[i or 1]; if p then return unpack(p) end end
function Object:GetTop() return self._top or 0 end
function Object:GetLeft() return self._left or 0 end
function Object:GetBottom() return (self._top or 0) - self._h end
function Object:GetRight() return (self._left or 0) + self._w end
function Object:GetCenter() return (self._left or 0) + self._w / 2, (self._top or 0) - self._h / 2 end
function Object:GetEffectiveScale() return 1 end
function Object:SetScale(s) self._scale = s end
function Object:GetScale() return self._scale end
function Object:SetAlpha(a) self._alpha = a end
function Object:GetAlpha() return self._alpha end
function Object:SetFrameLevel(l) self._level = l end
function Object:GetFrameLevel() return self._level end
function Object:IsMouseOver() return false end
function Object:EnableMouse(v) self._mouse = v end
function Object:IsMouseEnabled() return self._mouse end

-- events ----------------------------------------------------------------------
function Object:RegisterEvent(e) self._events[e] = true; MOCK.eventFrames = MOCK.eventFrames or {}; MOCK.eventFrames[self] = true end
function Object:UnregisterEvent(e) self._events[e] = nil end
function Object:UnregisterAllEvents() self._events = {} end
function Object:IsEventRegistered(e) return self._events[e] end
function MOCK.FireEvent(e, ...)
    for f in pairs(MOCK.eventFrames or {}) do
        if f._events[e] then fire(f, "OnEvent", e, ...) end
    end
end

-- regions ---------------------------------------------------------------------
function Object:CreateTexture(name, layer)
    local t = newObject("Texture", name, nil)
    t._parent = self
    table.insert(self._regions, t)
    return t
end
function Object:CreateMaskTexture()
    local t = newObject("MaskTexture", nil, nil)
    t._parent = self
    return t
end
function Object:CreateFontString(name, layer, template)
    local t = newObject("FontString", name, nil)
    t._parent = self
    if template then t._font = "template" end
    table.insert(self._regions, t)
    return t
end
function Object:SetTexture(path)
    self._texture = path
    if type(path) == "string" then MOCK.textures[path] = (MOCK.textures[path] or 0) + 1 end
end
function Object:GetTexture() return self._texture end
function Object:SetColorTexture(r, g, b, a) self._color = { r, g, b, a } end
function Object:SetVertexColor(r, g, b, a) self._vertex = { r, g, b, a } end
function Object:GetVertexColor() local c = self._vertex or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end

-- text ------------------------------------------------------------------------
function Object:SetFont(path, size, flags)
    if type(path) ~= "string" or path == "" then return false end
    if MOCK.missingFonts and MOCK.missingFonts[path] then return false end
    self._font, self._fontSize, self._fontFlags = path, size, flags
    return true
end
function Object:GetFont() return self._font or "Fonts\\FRIZQT__.TTF", self._fontSize or 12, self._fontFlags end
function Object:SetText(t)
    if self._kind_ == "FontString" and not self._font then error("Font not set", 2) end
    t = (t == nil) and "" or tostring(t)
    local changed = t ~= self._text
    self._text = t
    if self._kind_ == "EditBox" and changed then fire(self, "OnTextChanged", false) end
end
function Object:SetFormattedText(fmt, ...) self:SetText(fmt:format(...)) end
function Object:GetText() return self._text end
function Object:GetStringWidth() return #(self._text or "") * 7 end
function Object:GetStringHeight()
    local w = (self._w and self._w > 0) and self._w or 400
    local lines = math.max(1, math.ceil(#(self._text or "") * 7 / w))
    return lines * 16
end
function Object:SetTextColor(r, g, b, a) self._textColor = { r, g, b, a } end
function Object:GetTextColor() local c = self._textColor or { 1, 1, 1, 1 }; return c[1], c[2], c[3], c[4] end

-- edit box --------------------------------------------------------------------
function Object:SetFocus() if not self._focus then self._focus = true; fire(self, "OnEditFocusGained") end end
function Object:ClearFocus() if self._focus then self._focus = false; fire(self, "OnEditFocusLost") end end
function Object:HasFocus() return self._focus end
function Object:Insert(t) self:SetText((self._text or "") .. t) end

-- scroll frame ----------------------------------------------------------------
function Object:SetScrollChild(c) self._scrollChild = c; c._parent = self end
function Object:GetScrollChild() return self._scrollChild end
function Object:GetVerticalScrollRange()
    local c = self._scrollChild
    return c and math.max(0, c._h - self._h) or 0
end
function Object:SetVerticalScroll(v) self._vscroll = v end
function Object:GetVerticalScroll() return self._vscroll or 0 end

-- tooltip ---------------------------------------------------------------------
function Object:SetOwner(o) self._owner = o; self._lines = {} end
function Object:GetOwner() return self._owner end
function Object:ClearLines() self._lines = {} end
function Object:AddLine(t) table.insert(self._lines, tostring(t)) end
function Object:AddDoubleLine(a, b) table.insert(self._lines, tostring(a) .. " | " .. tostring(b)) end
function Object:NumLines() return #(self._lines or {}) end

-- buttons -----------------------------------------------------------------------
function Object:Click(button) fire(self, "OnClick", button or "LeftButton", false) end
function Object:SetEnabled(v) self._enabledFlag = v end
function Object:IsEnabled() return self._enabledFlag ~= false end

--------------------------------------------------------------------------------
--  Globals
--------------------------------------------------------------------------------
function CreateFrame(kind, name, parent, template)
    local f = newObject(kind or "Frame", name, parent)
    if parent == nil and kind ~= "GameTooltip" then f._shown = true end
    return f
end

UIParent = newObject("Frame", "UIParent")
UIParent._w, UIParent._h = 1920, 1080
WorldFrame = UIParent
GameTooltip = newObject("GameTooltip", "GameTooltip", UIParent)
GameTooltip._lines = {}
GameTooltip._shown = false
ChatFrame1 = newObject("Frame", "ChatFrame1", UIParent); ChatFrame1._w = 430
Minimap = newObject("Frame", "Minimap", UIParent); Minimap._w = 200
GameFontNormal = newObject("Font"); GameFontNormal._font = "Fonts\\FRIZQT__.TTF"
ChatFontNormal = GameFontNormal
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(MOCK.printed, m) end }
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
UISpecialFrames = {}
SlashCmdList = {}
NONE = "None"
CLOSE = "Close"
RAID_CLASS_COLORS = {}
SettingsPanel = newObject("Frame", "SettingsPanel", UIParent); SettingsPanel._shown = false

ColorPickerFrame = newObject("Frame", "ColorPickerFrame", UIParent)
ColorPickerFrame._shown = false
ColorPickerFrame._rgb = { 1, 1, 1 }
function ColorPickerFrame:SetupColorPickerAndShow(info) self._info = info; self._rgb = { info.r, info.g, info.b }; self._a = info.opacity; self:Show() end
function ColorPickerFrame:GetColorRGB() return unpack(self._rgb) end
function ColorPickerFrame:GetColorAlpha() return self._a end

Enum = { UITextureSliceMode = { Stretched = 0, Tiled = 1 } }

function GetCursorPosition() return MOCK.cursor[1], MOCK.cursor[2] end
function GetLocale() return MOCK.locale or "enUS" end
function GetTime() return MOCK.time or 100 end
function GetFramerate() return 60 end
function GetNetStats() return 0, 0, 20, 25 end
function InCombatLockdown() return MOCK.combat or false end
function GetMoney() return 12345678 end
function GetMoneyString(c) return tostring(math.floor(c / 10000)) .. "g" end
function BreakUpLargeNumbers(n) return tostring(n) end
function ReloadUI() MOCK.reloaded = true end
function securecall(fn, ...) if type(fn) == "string" then fn = _G[fn] end; if fn then return fn(...) end end
function hooksecurefunc() end
function issecretvalue() return false end
function geterrorhandler() return function(err) table.insert(MOCK.errors, debug.traceback(tostring(err), 2)) end end
function seterrorhandler() end
function Ambiguate(n) return n end
function UnitName() return "Tester" end
function UnitClass() return "Priest", "PRIEST" end
function UnitFactionGroup() return "Alliance" end
function UnitLevel() return 80 end
function GetRealmName() return "Realm" end
function IsInGroup() return false end
function IsInRaid() return false end
function GetNumGroupMembers() return 0 end
function ToggleCharacter() end
function HideUIPanel() end
function PlaySound() end
tinsert, tremove, wipe = table.insert, table.remove, function(t) for k in pairs(t) do t[k] = nil end return t end
strsplit = function(sep, s) local out = {} for p in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = p end return unpack(out) end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
format, floor, ceil, abs = string.format, math.floor, math.ceil, math.abs
date = os.date
time = os.time

C_Timer = {
    After = function(_, fn) table.insert(MOCK.timers, fn) end,
    NewTicker = function(_, fn) return { Cancel = function() end, _fn = fn } end,
    NewTimer = function(_, fn) table.insert(MOCK.timers, fn); return { Cancel = function() end } end,
}
function MOCK.FlushTimers()
    for _ = 1, 10 do
        local list = MOCK.timers
        if #list == 0 then return end
        MOCK.timers = {}
        for _, fn in ipairs(list) do
            local ok, err = pcall(fn)
            if not ok then table.insert(MOCK.errors, "timer: " .. tostring(err)) end
        end
    end
end

C_AddOns = { GetAddOnMetadata = function(_, k) if k == "Version" then return MOCK.version end end,
             IsAddOnLoaded = function() return false end }
C_WowTokenPublic = {
    UpdateMarketPrice = function() MOCK.tokenRequests = (MOCK.tokenRequests or 0) + 1 end,
    GetCurrentMarketPrice = function() return MOCK.tokenPrice end,
}
Settings = {
    RegisterCanvasLayoutCategory = function(panel, name) return { panel = panel, name = name } end,
    RegisterAddOnCategory = function() end,
}

-- Real LibStub (tiny), the addon's libraries register with it.
do
    local LibStub = { libs = {}, minors = {} }
    function LibStub:NewLibrary(major, minor)
        minor = tonumber(tostring(minor):match("%d+")) or 0
        local old = self.minors[major]
        if old and old >= minor then return nil end
        self.minors[major] = minor
        self.libs[major] = self.libs[major] or {}
        return self.libs[major], old
    end
    function LibStub:GetLibrary(major, silent)
        if not self.libs[major] and not silent then error("Cannot find a library instance of " .. tostring(major)) end
        return self.libs[major], self.minors[major]
    end
    function LibStub:IterateLibraries() return pairs(self.libs) end
    setmetatable(LibStub, { __call = LibStub.GetLibrary })
    _G.LibStub = LibStub
end

--------------------------------------------------------------------------------
--  EllesmereUI stand-in (only what DataBars touches)
--------------------------------------------------------------------------------
EllesmereUI = {
    Lite = { NewAddon = function(name) local a = { name = name }; MOCK.addon = a; return a end },
    GetAccentColor = function() return 12 / 255, 210 / 255, 157 / 255 end,
    GetFontPath = function() return "Fonts\\EllesmereUI.ttf" end,
    PP = { mult = 1, CreateBorder = function() end },
    RegAccent = function(_, t) MOCK.accentCallback = t and t.fn end,
    ToggleUnlockMode = function() MOCK.unlocked = true end,
    IsUnlockModeActive = function() return false end,
    EnsureLoaded = function() end,
    popups = {},
}
function EllesmereUI:ShowInputPopup(o) table.insert(self.popups, { kind = "input", o = o }); if MOCK.autoInput then o.onConfirm(MOCK.autoInput) end end
function EllesmereUI:ShowConfirmPopup(o) table.insert(self.popups, { kind = "confirm", o = o }); if MOCK.autoConfirm then o.onConfirm() end end
function EllesmereUI:ShowExportPopup(s) table.insert(self.popups, { kind = "export", s = s }); MOCK.lastExport = s end
function EllesmereUI:ShowImportPopup(fn) table.insert(self.popups, { kind = "import", fn = fn }); if MOCK.autoImport then fn(MOCK.autoImport) end end
-- Unlock-mode registration API used by Modules/Anchor.lua
EllesmereUI.RegisterUnlockElements = function() end
EllesmereUI.NotifyElementResized = function() end

--------------------------------------------------------------------------------
--  Lua 5.1's xpcall drops extra arguments; the client's passes them on.
--------------------------------------------------------------------------------
do
    local raw = xpcall
    function xpcall(fn, handler, ...)
        local n, args = select("#", ...), { ... }
        return raw(function() return fn(unpack(args, 1, n)) end, handler)
    end
end

--------------------------------------------------------------------------------
--  Loose game API used by the datatexts. Numbers are plain, namespaces answer
--  any function with nil. Enough for the datatexts to draw; not a test of them.
--------------------------------------------------------------------------------
local function ns_(t) return setmetatable(t or {}, { __index = function() return function() end end }) end
C_Bank, C_ChallengeMode, C_ClassTalents, C_Container = ns_(), ns_(), ns_(), ns_()
C_CurrencyInfo, C_EquipmentSet, C_FriendList, C_GuildInfo = ns_(), ns_(), ns_(), ns_()
C_Item, C_Map, C_MythicPlus, C_PlayerInfo, C_PvP = ns_(), ns_(), ns_(), ns_(), ns_()
C_Reputation, C_Traits, C_WeeklyRewards = ns_(), ns_(), ns_()
C_DateAndTime = ns_({ GetCurrentCalendarTime = function() return { hour = 12, minute = 5, weekday = 1, month = 1, monthDay = 1, year = 2026 } end })
local zero = function() return 0 end
for _, n in ipairs({ "BNGetNumFriends", "GetCombatRatingBonus", "GetCritChance", "GetHaste", "GetMastery",
    "GetMasteryEffect", "GetVersatilityBonus", "GetGuildBankMoney", "GetNumGuildMembers", "GetNumSpecializations",
    "GetNumAddOns", "GetAddOnMemoryUsage", "GetXPExhaustion", "UnitHonor", "UnitHonorLevel", "UnitXP",
    "GetDungeonDifficultyID", "GetRaidDifficultyID", "GetLegacyRaidDifficultyID", "GetLootSpecialization",
    "GetSpecialization" }) do _G[n] = zero end
UnitHonorMax, UnitXPMax = function() return 1 end, function() return 1 end
GetGameTime = function() return 12, 5 end
GetAverageItemLevel = function() return 700, 698, 699 end
GetInventoryItemDurability = function() return 80, 100 end
GetInventoryItemLink = function() end
GetUnitSpeed = function() return 7, 7, 7, 4.5 end
GetSpecializationInfo = function() return 256, "Discipline", "", 0, "HEALER" end
GetSpecializationInfoByID = GetSpecializationInfo
GetDifficultyInfo = function() return "Normal" end
GetZoneText = function() return "Dornogal" end
GetMinimapZoneText = GetZoneText
IsInGuild, HasNewMail, IsXPUserDisabled = function() return false end, function() return false end, function() return false end
GetLatestThreeSenders = function() end
GetAddOnInfo = function() return "x", "x" end
IsAddOnLoaded = function() return false end
UpdateAddOnMemoryUsage, RequestRaidInfo = function() end, function() end
GetGuildRosterInfo = function() end
SetDungeonDifficultyID, SetRaidDifficultyID, SetLegacyRaidDifficultyID, SetLootSpecialization = zero, zero, zero, zero
BASE_MOVEMENT_SPEED, CR_SPEED, CR_VERSATILITY_DAMAGE_DONE, NUM_TOTAL_EQUIPPED_BAG_SLOTS = 7, 14, 29, 5
MenuUtil = ns_()

-- CallbackHandler-1.0 (LibDataBroker needs it; EllesmereUI ships it in game).
do
    local CBH = LibStub:NewLibrary("CallbackHandler-1.0", 7)
    function CBH:New(target)
        local registry = { recurse = 0, events = setmetatable({}, { __index = function(t, k) t[k] = {}; return t[k] end }) }
        target.RegisterCallback = function(_, ev, fn) registry.events[ev][fn] = fn end
        target.UnregisterCallback = function(_, ev, fn) registry.events[ev][fn] = nil end
        target.UnregisterAllCallbacks = function() end
        function registry:Fire(ev, ...) for _, fn in pairs(self.events[ev]) do if type(fn) == "function" then fn(ev, ...) end end end
        return registry
    end
end

-- Animation groups (LibDBIcon fades its button).
function Object:CreateAnimationGroup()
    local g = newObject("AnimationGroup")
    function g:CreateAnimation() return newObject("Animation") end
    function g:Play() end
    function g:Stop() end
    function g:IsPlaying() return false end
    return g
end
