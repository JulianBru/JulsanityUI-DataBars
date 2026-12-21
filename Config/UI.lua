--------------------------------------------------------------------------------
--  Config/UI.lua  -  Rounded widget toolkit for the 2.0 options window
--
--  The look comes from Priest Assist 2.0: blue-tinted greys, Titillium Web Bold
--  and rounded corners. A backdrop cannot round anything, so every surface is
--  two nine-sliced white textures (a filled rounded rectangle and a one-pixel
--  ring of the same shape) recoloured with SetVertexColor.
--
--  The accent follows EllesmereUI (GetAccentColor). General > "Use the
--  EllesmereUI accent colour" switched off paints the accent plain white.
--
--  Everything here is self-contained: no EllesmereUI widget factory is needed
--  to draw the window any more, only its accent, its popups and its fonts.
--------------------------------------------------------------------------------
local _, ns = ...
local UI = {}
ns.UI = UI

local L = ns.L
local floor, max, min = math.floor, math.max, math.min

local MEDIA = "Interface\\AddOns\\" .. ns.FOLDER .. "\\Media\\"
UI.MEDIA = MEDIA

--------------------------------------------------------------------------------
--  Palette
--------------------------------------------------------------------------------
local C = {
    bg        = { 0.055, 0.063, 0.078, 0.98 },
    bgPanel   = { 0.075, 0.086, 0.106, 1.00 },
    bgWidget  = { 0.102, 0.114, 0.141, 1.00 },
    bgHover   = { 0.137, 0.157, 0.200, 1.00 },
    bgInput   = { 0.043, 0.047, 0.059, 1.00 },
    border    = { 0.149, 0.165, 0.196, 1.00 },
    separator = { 0.137, 0.149, 0.176, 1.00 },
    text      = { 0.914, 0.922, 0.933, 1.00 },
    textDim   = { 0.604, 0.631, 0.678, 1.00 },
    textMuted = { 0.365, 0.392, 0.439, 1.00 },
    danger    = { 1.000, 0.502, 0.502, 1.00 },
    white     = { 1.000, 1.000, 1.000, 1.00 },
    accent    = { 0.047, 0.824, 0.616, 1.00 },
    onAccent  = { 0.055, 0.063, 0.078, 1.00 },
}
UI.C = C

local CLEAR = { 0, 0, 0, 0 }

--------------------------------------------------------------------------------
--  Accent
--------------------------------------------------------------------------------
-- Repaints for when the accent changes, keyed by the owning widget. Widgets of
-- the window chrome live for the session; widgets of a page are thrown away on
-- every rebuild, so they register into the page's own scope, which is replaced
-- (and forgotten) when the next page is built.
local persistent = {}
local livePage, capturing = nil, nil

function UI.OnAccent(owner, fn)
    (capturing or persistent)[owner] = fn
end

--- Start collecting accent listeners for a freshly built page.
function UI.BeginPageScope()
    livePage = {}
    capturing = livePage
end

--- Collect into a throwaway table (pages built only to index them for search).
function UI.BeginScratchScope()
    capturing = {}
end

function UI.EndPageScope()
    capturing = nil
end

function UI.UsesEUIAccent()
    local g = ns.General and ns.General()
    return not (g and g.useAccent == false)
end

--- Re-read the accent (EllesmereUI or white) and repaint every listener.
function UI.RefreshAccent()
    local r, g, b = 1, 1, 1
    if UI.UsesEUIAccent() and ns.EUI and ns.EUI.GetAccent then
        r, g, b = ns.EUI:GetAccent()
    end
    C.accent[1], C.accent[2], C.accent[3] = r, g, b
    -- Text on an accent surface: dark on a light accent, white on a dark one.
    local lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    local on = (lum > 0.55) and C.bg or C.white
    C.onAccent[1], C.onAccent[2], C.onAccent[3] = on[1], on[2], on[3]
    for _, list in ipairs({ persistent, livePage or {} }) do
        for owner, fn in pairs(list) do
            local ok, err = pcall(fn, owner)
            if not ok and ns.Debug then ns.Debug.Log("accent repaint failed: %s", tostring(err)) end
        end
    end
end

function UI.Accent(alpha)
    return C.accent[1], C.accent[2], C.accent[3], alpha or 1
end

function UI.AccentHex()
    return ("%02x%02x%02x"):format(floor(C.accent[1] * 255 + 0.5), floor(C.accent[2] * 255 + 0.5), floor(C.accent[3] * 255 + 0.5))
end

--------------------------------------------------------------------------------
--  Rounded skin
--------------------------------------------------------------------------------
local ROUND = {
    [3] = { file = "round-3", margin = 4 },
    [5] = { file = "round-5", margin = 6 },
    [8] = { file = "round-8", margin = 9 },
}

local function Slice(texture, path, margin)
    texture:SetTexture(path)
    if texture.SetTextureSliceMargins and Enum and Enum.UITextureSliceMode then
        texture:SetTextureSliceMargins(margin, margin, margin, margin)
        texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
    end
end
UI.Slice = Slice

local skins = setmetatable({}, { __mode = "k" })

--- Paint `frame` as a rounded box. Textures are created on the first call and
--- only recoloured afterwards, so this is cheap enough for hover handlers.
function UI.Skin(frame, bg, border, radius)
    local skin = skins[frame]
    if not skin then
        local shape = ROUND[radius or 5] or ROUND[5]
        skin = { fill = frame:CreateTexture(nil, "BACKGROUND"), edge = frame:CreateTexture(nil, "BORDER") }
        skin.fill:SetAllPoints(); skin.edge:SetAllPoints()
        Slice(skin.fill, MEDIA .. "UI\\" .. shape.file .. ".tga", shape.margin)
        Slice(skin.edge, MEDIA .. "UI\\" .. shape.file .. "-border.tga", shape.margin)
        skins[frame] = skin
    end
    bg, border = bg or C.bg, border or C.border
    skin.fill:SetVertexColor(bg[1], bg[2], bg[3], bg[4] or 1)
    skin.edge:SetVertexColor(border[1], border[2], border[3], border[4] or 1)
end

local function Tex(parent, layer, color)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    if color then t:SetColorTexture(color[1], color[2], color[3], color[4] or 1) end
    return t
end
UI.Tex = Tex

--------------------------------------------------------------------------------
--  Font
--------------------------------------------------------------------------------
local UI_FONT = MEDIA .. "Fonts\\TitilliumWeb-Bold.ttf"
local NON_LATIN = { ruRU = true, koKR = true, zhCN = true, zhTW = true }

local function ClientFont()
    return (GameFontNormal and select(1, GameFontNormal:GetFont())) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

function UI.FontPath()
    if GetLocale and NON_LATIN[GetLocale()] then return ClientFont() end
    return UI_FONT
end

--- SetFont answers whether it worked: the font file is missing until the next
--- client restart after an update, so fall back to the client font then.
function UI.ApplyFont(widget, size, flags)
    if not widget:SetFont(UI.FontPath(), size, flags or "") then
        widget:SetFont(ClientFont(), size, flags or "")
    end
end

--------------------------------------------------------------------------------
--  Search label sink (the window indexes labels while it builds a page)
--------------------------------------------------------------------------------
local labelSink
function UI.SetLabelSink(fn) labelSink = fn end
local function Sink(text, frame)
    if labelSink and type(text) == "string" and text ~= "" then labelSink(text, frame) end
end

--------------------------------------------------------------------------------
--  Text
--------------------------------------------------------------------------------
function UI.Text(parent, text, color, size, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    UI.ApplyFont(fs, size or 14)
    fs:SetText(text or "")
    function fs:SetColor(c)
        self._color = c
        local t = (c == "accent") and C.accent or (type(c) == "table" and c) or C[c] or C.text
        self:SetTextColor(t[1], t[2], t[3], t[4] or 1)
    end
    fs:SetColor(color or "text")
    if color == "accent" then
        UI.OnAccent(fs, function(s) if s._color == "accent" then s:SetColor("accent") end end)
    end
    return fs
end

--------------------------------------------------------------------------------
--  Tooltip helper
--------------------------------------------------------------------------------
local function AttachTooltip(frame, title, body)
    if not (title or body) then return end
    frame:HookScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:ClearLines()
        if title then GameTooltip:AddLine(title, 1, 1, 1) end
        if body then GameTooltip:AddLine(body, 0.75, 0.78, 0.82, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
UI.AttachTooltip = AttachTooltip

--------------------------------------------------------------------------------
--  Button
--
--  kind: nil (plain), "accent" (filled accent), "danger" (red label),
--        "ghost" (no box until hovered), "dashed" (dim, for "+ Add")
--------------------------------------------------------------------------------
function UI.Button(parent, text, width, height, kind)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width or 140, height or 34)
    btn.kind = kind
    btn._kind = "button"
    btn.text = UI.Text(btn, text, "text", 14)
    btn.text:SetPoint("CENTER")
    btn.text:SetWordWrap(false)
    btn._enabled = true

    local function Paint(self)
        local k = self.kind
        if k == "accent" then
            UI.Skin(self, self._hovered and { C.accent[1] * 0.85, C.accent[2] * 0.85, C.accent[3] * 0.85, 1 } or C.accent, C.accent)
            self.text:SetColor(C.onAccent)
        elseif k == "ghost" then
            UI.Skin(self, self._hovered and C.bgHover or CLEAR, CLEAR)
            self.text:SetColor(self._hovered and "text" or "textDim")
        else
            local edge = self._edge or (self._hovered and C.accent) or C.border
            UI.Skin(self, self._hovered and C.bgHover or C.bgWidget, edge)
            if k == "danger" then self.text:SetColor("danger")
            elseif k == "dashed" then self.text:SetColor(self._hovered and "text" or "textDim")
            else self.text:SetColor("text") end
        end
    end
    btn.Paint = Paint

    function btn:SetLabel(t) self.text:SetText(t or "") end
    function btn:SetKind(k) self.kind = k; Paint(self) end
    --- An outline colour that overrides the hover outline (confirm states).
    function btn:SetEdge(c) self._edge = c; Paint(self) end
    function btn:SetEnabled(on)
        self._enabled = on ~= false
        self:SetAlpha(self._enabled and 1 or 0.45)
        self:EnableMouse(self._enabled)
    end
    function btn:SetIcon(path, size)
        size = size or 16
        self.icon = self.icon or self:CreateTexture(nil, "ARTWORK")
        self.icon:SetTexture(path)
        self.icon:SetSize(size, size)
        self.text:ClearAllPoints()
        self.text:SetPoint("CENTER", self, "CENTER", (size + 8) / 2, 0)
        self.icon:ClearAllPoints()
        self.icon:SetPoint("RIGHT", self.text, "LEFT", -8, 0)
    end
    function btn:SetOnClick(fn) self:SetScript("OnClick", fn) end

    btn:SetScript("OnEnter", function(self) self._hovered = true; Paint(self) end)
    btn:SetScript("OnLeave", function(self) self._hovered = false; Paint(self) end)
    btn:SetScript("OnHide", function(self) self._hovered = false; Paint(self) end)
    btn:RegisterForClicks("LeftButtonUp")
    Paint(btn)
    UI.OnAccent(btn, Paint)
    Sink(text, btn)
    return btn
end

--------------------------------------------------------------------------------
--  Check box (box + label; the whole row is the click target)
--------------------------------------------------------------------------------
function UI.Check(parent, label, width)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(width or 300, 24)
    row._checked = false
    row._enabled = true
    row._kind = "check"

    local box = CreateFrame("Frame", nil, row)
    box:SetSize(20, 20)
    box:SetPoint("LEFT", 0, 0)
    local tick = box:CreateTexture(nil, "OVERLAY")
    tick:SetPoint("TOPLEFT", 2, -2); tick:SetPoint("BOTTOMRIGHT", -2, 2)
    tick:SetTexture(MEDIA .. "UI\\check.tga")
    row.box, row.tick = box, tick

    row.label = UI.Text(row, label, "text", 15)
    row.label:SetPoint("LEFT", box, "RIGHT", 10, 0)
    row.label:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)

    local function Paint(self)
        if self._checked then
            UI.Skin(box, C.accent, C.accent, 3)
            tick:SetVertexColor(C.onAccent[1], C.onAccent[2], C.onAccent[3], 1)
            tick:Show()
        else
            UI.Skin(box, C.bgInput, self._hovered and C.accent or C.border, 3)
            tick:Hide()
        end
    end

    function row:SetChecked(v) self._checked = v and true or false; Paint(self) end
    function row:GetChecked() return self._checked end
    function row:SetEnabled(on)
        self._enabled = on ~= false
        self:SetAlpha(self._enabled and 1 or 0.4)
        self:EnableMouse(self._enabled)
    end
    function row:SetOnChange(fn) self._onChange = fn end

    row:SetScript("OnClick", function(self)
        self._checked = not self._checked
        Paint(self)
        if self._onChange then self._onChange(self._checked) end
    end)
    row:SetScript("OnEnter", function(self) self._hovered = true; Paint(self) end)
    row:SetScript("OnLeave", function(self) self._hovered = false; Paint(self) end)
    Paint(row)
    UI.OnAccent(row, Paint)
    Sink(label, row)
    return row
end

--------------------------------------------------------------------------------
--  Slider (label + value on one line above a track; drag, click or wheel)
--------------------------------------------------------------------------------
local function Round(v, step)
    local r = floor(v / step + 0.5) * step
    -- Strip float noise from steps like 0.05.
    return tonumber(("%.4f"):format(r))
end

function UI.Slider(parent, label, width, low, high, step, fmt)
    local W = width or 300
    step = (step and step > 0) and step or 1
    local sl = CreateFrame("Frame", nil, parent)
    sl:SetSize(W, 40)
    sl._value, sl._enabled = low, true
    sl._kind = "slider"

    sl.label = UI.Text(sl, label, "text", 15)
    sl.label:SetPoint("TOPLEFT", 0, 0)
    sl.valueText = UI.Text(sl, "", "textDim", 14)
    sl.valueText:SetPoint("TOPRIGHT", 0, 0)

    local track = Tex(sl, "BACKGROUND", C.bgInput)
    track:SetPoint("BOTTOMLEFT", 0, 6); track:SetPoint("BOTTOMRIGHT", 0, 6)
    track:SetHeight(5)
    local fill = Tex(sl, "ARTWORK")
    fill:SetPoint("LEFT", track, "LEFT", 0, 0)
    fill:SetHeight(5)
    local thumb = sl:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(MEDIA .. "UI\\circle.tga")
    thumb:SetSize(16, 16)
    sl.track, sl.fill, sl.thumb = track, fill, thumb

    local function Paint()
        local a = sl._enabled and C.accent or C.textMuted
        fill:SetColorTexture(a[1], a[2], a[3], 1)
        local t = sl._enabled and C.white or C.textDim
        thumb:SetVertexColor(t[1], t[2], t[3], 1)
    end

    local function Show(v)
        local frac = (high > low) and ((v - low) / (high - low)) or 0
        local px = W * max(0, min(1, frac))
        fill:SetWidth(max(0.001, px))
        thumb:ClearAllPoints()
        thumb:SetPoint("CENTER", track, "LEFT", px, 0)
        if type(fmt) == "function" then sl.valueText:SetText(fmt(v))
        elseif fmt == "%" then sl.valueText:SetText(("%d%%"):format(floor(v * 100 + 0.5)))
        elseif fmt then sl.valueText:SetText(fmt:format(v))
        else sl.valueText:SetText(tostring(v)) end
    end

    local function Set(v, fire)
        v = max(low, min(high, Round(v, step)))
        if v == sl._value and not fire then Show(v); return end
        local changed = v ~= sl._value
        sl._value = v
        Show(v)
        if fire and changed and sl._onChange then sl._onChange(v) end
    end

    local hit = CreateFrame("Button", nil, sl)
    hit:SetPoint("BOTTOMLEFT", -8, -2); hit:SetPoint("BOTTOMRIGHT", 8, -2)
    hit:SetHeight(20)
    hit:EnableMouseWheel(true)
    local function FromCursor()
        local x = GetCursorPosition() / (sl:GetEffectiveScale() or 1)
        local left = track:GetLeft() or 0
        return low + max(0, min(1, (x - left) / W)) * (high - low)
    end
    hit:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" or not sl._enabled then return end
        Set(FromCursor(), true)
        hit:SetScript("OnUpdate", function() Set(FromCursor(), true) end)
    end)
    hit:SetScript("OnMouseUp", function() hit:SetScript("OnUpdate", nil) end)
    hit:SetScript("OnHide", function() hit:SetScript("OnUpdate", nil) end)
    hit:SetScript("OnMouseWheel", function(_, delta)
        if sl._enabled then Set(sl._value + delta * step, true) end
    end)
    sl.hit = hit

    function sl:SetValue(v) Set(tonumber(v) or low, false) end
    function sl:GetValue() return self._value end
    function sl:SetOnChange(fn) self._onChange = fn end
    function sl:SetEnabled(on)
        self._enabled = on ~= false
        hit:EnableMouse(self._enabled)
        self.label:SetColor(self._enabled and "text" or "textDim")
        Paint()
    end
    --- Test hook: behave as if the user dragged to `v`.
    function sl:Drag(v) Set(v, true) end

    Paint(); Show(low)
    UI.OnAccent(sl, Paint)
    Sink(label, sl)
    return sl
end

--------------------------------------------------------------------------------
--  Shared dropdown menu
--
--  One list frame for every dropdown in the window, re-filled when a dropdown
--  opens. Parented to UIParent so it can hang past the window's edge.
--------------------------------------------------------------------------------
local MENU_ROWS, ROW_H = 10, 26
local menu

local function BuildMenu()
    menu = CreateFrame("Frame", "JulsanityDataBarMenu", UIParent)
    menu:SetFrameStrata("TOOLTIP")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:EnableMouseWheel(true)
    UI.Skin(menu, C.bgPanel, C.border, 5)
    menu.rows = {}
    menu.offset = 0
    for i = 1, MENU_ROWS do
        local r = CreateFrame("Button", nil, menu)
        r:SetHeight(ROW_H - 2)
        r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * ROW_H)
        r:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * ROW_H)
        r.text = UI.Text(r, "", "text", 14)
        r.text:SetPoint("LEFT", 10, 0); r.text:SetPoint("RIGHT", -10, 0)
        r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
        r:SetScript("OnEnter", function(self) UI.Skin(self, C.bgHover, CLEAR, 3) end)
        r:SetScript("OnLeave", function(self)
            UI.Skin(self, self._selected and C.bgWidget or CLEAR, CLEAR, 3)
        end)
        r:SetScript("OnClick", function(self)
            local owner, value = menu.owner, self.value
            UI.CloseMenu()
            if owner and owner._onPick then owner._onPick(value) end
        end)
        menu.rows[i] = r
    end
    -- Scroll position marker on the right edge when the list is longer.
    menu.bar = Tex(menu, "OVERLAY", C.textMuted)
    menu.bar:SetWidth(3)
    menu:SetScript("OnMouseWheel", function(_, delta)
        local maxOff = max(0, #menu.items - MENU_ROWS)
        menu.offset = max(0, min(maxOff, menu.offset - delta * 2))
        UI.RefreshMenu()
    end)
    menu:Hide()
    if UISpecialFrames then tinsert(UISpecialFrames, "JulsanityDataBarMenu") end
end

function UI.RefreshMenu()
    if not menu then return end
    local items = menu.items or {}
    for i, r in ipairs(menu.rows) do
        local it = items[menu.offset + i]
        if it then
            r.value = it.value
            r.text:SetText(it.text)
            r._selected = (menu.owner and it.value == menu.owner._value) and true or false
            r.text:SetColor(r._selected and "accent" or "text")
            UI.Skin(r, r._selected and C.bgWidget or CLEAR, CLEAR, 3)
            r:Show()
        else
            r.value = nil
            r:Hide()
        end
    end
    local shown = min(#items, MENU_ROWS)
    menu:SetHeight(max(1, shown) * ROW_H + 8)
    if #items > MENU_ROWS then
        local track = shown * ROW_H
        local h = max(20, track * MENU_ROWS / #items)
        local maxOff = #items - MENU_ROWS
        menu.bar:SetHeight(h)
        menu.bar:ClearAllPoints()
        menu.bar:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -2, -4 - (track - h) * (menu.offset / maxOff))
        menu.bar:Show()
    else
        menu.bar:Hide()
    end
end

function UI.OpenMenu(owner, items, anchor, width)
    if not menu then BuildMenu() end
    if menu:IsShown() and menu.owner == owner then UI.CloseMenu(); return end
    menu.owner, menu.items = owner, items
    menu.offset = 0
    for i, it in ipairs(items) do
        if it.value == owner._value then
            menu.offset = max(0, min(#items - MENU_ROWS, i - floor(MENU_ROWS / 2)))
            break
        end
    end
    local own, screen = anchor:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if own and screen and own > 0 and screen > 0 then menu:SetScale(own / screen) end
    menu:ClearAllPoints()
    width = width or anchor:GetWidth()
    if width > (anchor:GetWidth() or 0) + 1 then
        -- Wider than its field (search results): grow to the left, into the window.
        menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -3)
    else
        menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -3)
    end
    menu:SetWidth(width)
    menu:SetFrameLevel((anchor:GetFrameLevel() or 1) + 50)
    UI.RefreshMenu()
    menu:Show()
end

function UI.CloseMenu()
    if menu then menu:Hide(); menu.owner = nil end
end

function UI.MenuOwner() return menu and menu:IsShown() and menu.owner end
function UI.Menu() return menu end

--------------------------------------------------------------------------------
--  Dropdown
--------------------------------------------------------------------------------
function UI.Dropdown(parent, width, height)
    local dd = CreateFrame("Button", nil, parent)
    dd:SetSize(width or 200, height or 34)
    dd.items = {}
    dd._kind = "dropdown"
    dd.text = UI.Text(dd, "", "text", 14)
    dd.text:SetPoint("LEFT", 12, 0); dd.text:SetPoint("RIGHT", -28, 0)
    dd.text:SetJustifyH("LEFT"); dd.text:SetWordWrap(false)

    -- Chevron from two rotated lines (font-independent).
    for _, a in ipairs({ -1, 1 }) do
        local l = Tex(dd, "OVERLAY", C.textDim)
        l:SetSize(7, 1.6)
        l:SetPoint("CENTER", dd, "RIGHT", -15 + a * 2.4, 0)
        l:SetRotation(math.rad(45) * -a)
    end

    local function Paint(self)
        local open = UI.MenuOwner() == self
        UI.Skin(self, self._hovered and C.bgHover or C.bgInput, (self._hovered or open) and C.accent or C.border)
    end

    function dd:SetItems(items) self.items = items or {}; self:SetValue(self._value) end
    function dd:SetValue(v)
        self._value = v
        for _, it in ipairs(self.items) do
            if it.value == v then self.text:SetText(it.text); return end
        end
        self.text:SetText(v ~= nil and tostring(v) or "")
    end
    function dd:GetValue() return self._value end
    function dd:SetOnSelect(fn) self._onSelect = fn end
    function dd:SetEnabled(on)
        self._enabled = on ~= false
        self:SetAlpha(self._enabled and 1 or 0.45)
        self:EnableMouse(self._enabled)
    end
    --- Test hook / programmatic pick.
    function dd:Pick(v) self._onPick(v) end
    dd._onPick = function(v)
        dd:SetValue(v)
        Paint(dd)
        if dd._onSelect then dd._onSelect(v) end
    end

    dd:SetScript("OnClick", function(self) UI.OpenMenu(self, self.items, self); Paint(self) end)
    dd:SetScript("OnEnter", function(self) self._hovered = true; Paint(self) end)
    dd:SetScript("OnLeave", function(self) self._hovered = false; Paint(self) end)
    dd:SetScript("OnHide", function(self) if UI.MenuOwner() == self then UI.CloseMenu() end end)
    Paint(dd)
    UI.OnAccent(dd, Paint)
    return dd
end

--------------------------------------------------------------------------------
--  Single-line input (commits on Enter or when focus is lost)
--------------------------------------------------------------------------------
function UI.Input(parent, width, height, placeholder)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(width or 200, height or 34)
    box._kind = "input"
    UI.Skin(box, C.bgInput, C.border)
    local eb = CreateFrame("EditBox", nil, box)
    eb:SetPoint("TOPLEFT", 12, -2); eb:SetPoint("BOTTOMRIGHT", -12, 2)
    eb:SetAutoFocus(false)
    UI.ApplyFont(eb, 14, "")
    eb:SetTextColor(C.text[1], C.text[2], C.text[3], 1)
    box.editBox = eb
    local hint = UI.Text(box, placeholder or "", "textMuted", 14)
    hint:SetPoint("LEFT", 12, 0)
    box.hint = hint

    local function Commit()
        if box._onCommit then box._onCommit(eb:GetText() or "") end
    end
    eb:SetScript("OnTextChanged", function(self) hint:SetShown((self:GetText() or "") == "") end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEscapePressed", function(self)
        self:SetText(box._value or "")
        self:ClearFocus()
    end)
    eb:SetScript("OnEditFocusGained", function() UI.Skin(box, C.bgInput, C.accent) end)
    eb:SetScript("OnEditFocusLost", function()
        UI.Skin(box, C.bgInput, C.border)
        Commit()
    end)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function() eb:SetFocus() end)

    function box:SetText(t) self._value = t or ""; eb:SetText(self._value); hint:SetShown(self._value == "") end
    function box:GetText() return eb:GetText() or "" end
    function box:SetOnCommit(fn) self._onCommit = fn end
    --- Test hook: type `t` and press Enter.
    function box:Type(t) eb:SetText(t); Commit() end
    return box
end

--------------------------------------------------------------------------------
--  Colour swatch (opens Blizzard's colour picker)
--------------------------------------------------------------------------------
local function OpenColorPicker(r, g, b, a, hasAlpha, onChange)
    if not ColorPickerFrame then return end
    local prev = { r, g, b, a }
    local function Read()
        local nr, ng, nb = ColorPickerFrame:GetColorRGB()
        local na = a
        if hasAlpha then
            if ColorPickerFrame.GetColorAlpha then na = ColorPickerFrame:GetColorAlpha()
            elseif OpacitySliderFrame then na = 1 - OpacitySliderFrame:GetValue() end
        end
        onChange(nr, ng, nb, na)
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b, opacity = a, hasOpacity = hasAlpha,
            swatchFunc = Read, opacityFunc = Read,
            cancelFunc = function() onChange(prev[1], prev[2], prev[3], prev[4]) end,
        })
    end
end
UI.OpenColorPicker = OpenColorPicker

function UI.Swatch(parent, get, set, hasAlpha)
    local sw = CreateFrame("Button", nil, parent)
    sw:SetSize(46, 26)
    sw._kind = "swatch"
    local chip = sw:CreateTexture(nil, "ARTWORK")
    chip:SetPoint("TOPLEFT", 4, -4); chip:SetPoint("BOTTOMRIGHT", -4, 4)
    sw.chip = chip
    local function Paint(self)
        local r, g, b, a = get()
        chip:SetColorTexture(r or 1, g or 1, b or 1, a or 1)
        UI.Skin(self, C.bgInput, self._hovered and C.accent or C.border)
    end
    sw.Paint = Paint
    sw:SetScript("OnClick", function(self)
        local r, g, b, a = get()
        OpenColorPicker(r or 1, g or 1, b or 1, a or 1, hasAlpha, function(nr, ng, nb, na)
            set(nr, ng, nb, na)
            Paint(self)
        end)
    end)
    sw:SetScript("OnEnter", function(self) self._hovered = true; Paint(self) end)
    sw:SetScript("OnLeave", function(self) self._hovered = false; Paint(self) end)
    function sw:SetEnabled(on) self:SetAlpha(on == false and 0.4 or 1); self:EnableMouse(on ~= false) end
    Paint(sw)
    UI.OnAccent(sw, Paint)
    return sw
end

--------------------------------------------------------------------------------
--  Segmented control (Corners: Square / 3 / 5 / 8 / Custom, the tab row, ...)
--------------------------------------------------------------------------------
function UI.Segment(parent, width, height, items, textSize)
    local seg = CreateFrame("Frame", nil, parent)
    seg:SetSize(width, height or 40)
    UI.Skin(seg, C.bgInput, C.border)
    seg.buttons = {}
    seg._kind = "segment"
    local n = #items
    local inner = width - 6
    local bw = (inner - (n - 1) * 2) / n
    for i, it in ipairs(items) do
        local b = CreateFrame("Button", nil, seg)
        b:SetSize(bw, (height or 40) - 6)
        b:SetPoint("LEFT", seg, "LEFT", 3 + (i - 1) * (bw + 2), 0)
        b.value = it.value
        b.text = UI.Text(b, it.text, "textDim", textSize or 14)
        b.text:SetPoint("CENTER")
        b:SetScript("OnClick", function(self)
            seg:SetValue(self.value)
            if seg._onChange then seg._onChange(self.value) end
        end)
        b:SetScript("OnEnter", function(self)
            if seg._value ~= self.value then self.text:SetColor("text") end
        end)
        b:SetScript("OnLeave", function(self)
            if seg._value ~= self.value then self.text:SetColor("textDim") end
        end)
        seg.buttons[i] = b
        Sink(it.text, b)
    end
    local function Paint()
        for _, b in ipairs(seg.buttons) do
            if b.value == seg._value then
                UI.Skin(b, C.accent, C.accent, 3)
                b.text:SetColor(C.onAccent)
            else
                UI.Skin(b, CLEAR, CLEAR, 3)
                b.text:SetColor("textDim")
            end
        end
    end
    function seg:SetValue(v) self._value = v; Paint() end
    function seg:GetValue() return self._value end
    function seg:SetOnChange(fn) self._onChange = fn end
    function seg:Button(v)
        for _, b in ipairs(self.buttons) do if b.value == v then return b end end
    end
    Paint()
    UI.OnAccent(seg, Paint)
    return seg
end

--------------------------------------------------------------------------------
--  Card: a rounded panel with a title and a vertical stack of rows
--------------------------------------------------------------------------------
local PAD, ROW_GAP = 18, 14

local Card = {}
Card.__index = Card

function UI.Card(parent, width, title)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, 60)
    UI.Skin(f, C.bgPanel, C.border, 8)
    local self = setmetatable({ frame = f, width = width, inner = width - 2 * PAD, y = PAD }, Card)
    if title then
        local mark = Tex(f, "ARTWORK")
        mark:SetSize(3, 16)
        mark:SetPoint("TOPLEFT", PAD, -PAD - 2)
        local function PaintMark() mark:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1) end
        PaintMark()
        UI.OnAccent(mark, PaintMark)
        self.title = UI.Text(f, title, "text", 16)
        self.title:SetPoint("LEFT", mark, "RIGHT", 10, 0)
        self.y = PAD + 22
        local line = Tex(f, "ARTWORK", C.separator)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", PAD, -(self.y + 8))
        line:SetPoint("TOPRIGHT", -PAD, -(self.y + 8))
        self.y = self.y + 8 + 1 + ROW_GAP
        Sink(title, f)
    end
    return self
end

-- Place `w` as the next row, `h` high.
function Card:Place(w, h, indent)
    w:ClearAllPoints()
    w:SetPoint("TOPLEFT", self.frame, "TOPLEFT", PAD + (indent or 0), -self.y)
    self.y = self.y + h + ROW_GAP
    self.last = w
    return w
end

function Card:Gap(px) self.y = self.y + (px or 0) end

--- An "Info" button in the card's title row; hover shows `text`.
function Card:Info(text, title)
    local b = UI.Button(self.frame, L["Info"], 72, 28)
    b:SetIcon(MEDIA .. "Icons\\info.tga", 16)
    b:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -PAD + 4, -PAD + 2)
    AttachTooltip(b, title or (self.title and self.title:GetText()), text)
    self.info = b
    return b
end

function Card:Check(label, get, set)
    local c = UI.Check(self.frame, label, self.inner)
    c:SetChecked(get())
    c:SetOnChange(set)
    return self:Place(c, 24)
end

function Card:Slider(label, low, high, step, get, set, fmt)
    local s = UI.Slider(self.frame, label, self.inner, low, high, step, fmt)
    s:SetValue(get())
    s:SetOnChange(set)
    return self:Place(s, 40)
end

--- Label above a full-width dropdown. items = { {value=, text=}, ... }
function Card:Dropdown(label, items, get, set)
    local holder = CreateFrame("Frame", nil, self.frame)
    holder:SetSize(self.inner, 60)
    local lbl = UI.Text(holder, label, "text", 15)
    lbl:SetPoint("TOPLEFT", 0, 0)
    local dd = UI.Dropdown(holder, self.inner, 34)
    dd:SetPoint("BOTTOMLEFT", 0, 0)
    dd:SetItems(items)
    dd:SetValue(get())
    dd:SetOnSelect(set)
    holder.dropdown = dd
    Sink(label, holder)
    self:Place(holder, 60)
    return dd
end

--- Label left, dropdown right (compact rows such as per-slot options).
function Card:InlineDropdown(label, items, get, set, ddWidth)
    local holder = CreateFrame("Frame", nil, self.frame)
    holder:SetSize(self.inner, 34)
    local lbl = UI.Text(holder, label, "text", 15)
    lbl:SetPoint("LEFT", 0, 0)
    local dd = UI.Dropdown(holder, ddWidth or 210, 34)
    dd:SetPoint("RIGHT", 0, 0)
    lbl:SetPoint("RIGHT", dd, "LEFT", -10, 0)
    lbl:SetJustifyH("LEFT"); lbl:SetWordWrap(false)
    dd:SetItems(items)
    dd:SetValue(get())
    dd:SetOnSelect(set)
    Sink(label, holder)
    self:Place(holder, 34)
    return dd
end

function Card:InlineInput(label, get, set, placeholder, inputWidth)
    local holder = CreateFrame("Frame", nil, self.frame)
    holder:SetSize(self.inner, 34)
    local lbl = UI.Text(holder, label, "text", 15)
    lbl:SetPoint("LEFT", 0, 0)
    local box = UI.Input(holder, inputWidth or 210, 34, placeholder)
    box:SetPoint("RIGHT", 0, 0)
    lbl:SetPoint("RIGHT", box, "LEFT", -10, 0)
    lbl:SetJustifyH("LEFT"); lbl:SetWordWrap(false)
    box:SetText(get())
    box:SetOnCommit(set)
    Sink(label, holder)
    self:Place(holder, 34)
    return box
end

function Card:Swatch(label, get, set, hasAlpha)
    local holder = CreateFrame("Frame", nil, self.frame)
    holder:SetSize(self.inner, 26)
    local lbl = UI.Text(holder, label, "text", 15)
    lbl:SetPoint("LEFT", 0, 0)
    local sw = UI.Swatch(holder, get, set, hasAlpha)
    sw:SetPoint("RIGHT", 0, 0)
    holder.swatch = sw
    Sink(label, holder)
    self:Place(holder, 26)
    return sw
end

function Card:Button(text, onClick, kind, width)
    local b = UI.Button(self.frame, text, width or self.inner, 36, kind)
    b:SetOnClick(onClick)
    return self:Place(b, 36)
end

--- A grid of equal buttons. defs = { {text, onClick, kind}, ... }
function Card:Buttons(defs, cols)
    cols = cols or 2
    local gap = 10
    local bw = (self.inner - (cols - 1) * gap) / cols
    local rows = math.ceil(#defs / cols)
    local holder = CreateFrame("Frame", nil, self.frame)
    holder:SetSize(self.inner, rows * 36 + (rows - 1) * gap)
    holder.buttons = {}
    for i, d in ipairs(defs) do
        local b = UI.Button(holder, d[1], bw, 36, d[3])
        local r, c = floor((i - 1) / cols), (i - 1) % cols
        b:SetPoint("TOPLEFT", c * (bw + gap), -r * (36 + gap))
        b:SetOnClick(d[2])
        holder.buttons[i] = b
    end
    self:Place(holder, holder:GetHeight())
    return holder
end

function Card:Hint(text, color, size)
    local fs = UI.Text(self.frame, text, color or "textDim", size or 13)
    fs:SetWidth(self.inner)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    local h = max(16, (fs:GetStringHeight() or 16))
    return self:Place(fs, h)
end

function Card:Separator()
    local t = Tex(self.frame, "ARTWORK", C.separator)
    t:SetSize(self.inner, 1)
    return self:Place(t, 1)
end

--- Close the card: size it to its rows.
function Card:Finish()
    local h = self.y - ROW_GAP + PAD
    self.frame:SetHeight(max(h, 40))
    return self.frame:GetHeight()
end

--------------------------------------------------------------------------------
--  Two-column page layout
--------------------------------------------------------------------------------
local Columns = {}
Columns.__index = Columns
UI.COL_GAP = 16

function UI.Columns(parent, width, top)
    local colW = (width - UI.COL_GAP) / 2
    return setmetatable({ parent = parent, colW = colW, y = { top or 0, top or 0 } }, Columns)
end

--- New card in column 1 (left) or 2 (right). Remember to :Finish() it.
function Columns:Card(col, title)
    local card = UI.Card(self.parent, self.colW, title)
    card._col = col
    return card
end

--- Place a finished card at the bottom of its column.
function Columns:Add(card)
    local col = card._col or 1
    local h = card:Finish()
    card.frame:ClearAllPoints()
    card.frame:SetPoint("TOPLEFT", self.parent, "TOPLEFT", (col - 1) * (self.colW + UI.COL_GAP), -self.y[col])
    self.y[col] = self.y[col] + h + UI.COL_GAP
    return card
end

function Columns:Height()
    return max(self.y[1], self.y[2])
end
