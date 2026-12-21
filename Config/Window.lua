--------------------------------------------------------------------------------
--  Config/Window.lua  -  The 2.0 options window
--
--  960 x 728, rounded, in the look of Priest Assist 2.0 (Config/UI.lua):
--    header   logo, "JulsanityUI" in the accent, version, profile pill,
--             window scale (- 100% +), search, close
--    tabs     General / Layout / Appearance / DataTexts / Profiles / About
--    scope    which bar (or area) the page edits, plus short status messages
--    content  the page (Config/Options.lua), scrollable
--    footer   bar selector: four bars at a time, < > arrows and the mouse
--             wheel page through up to 10, + adds a bar, right-click a bar to
--             rename or remove it; Unlock Mode and Reset Position
--------------------------------------------------------------------------------
local _, ns = ...
local Window = ns.Window or {}
ns.Window = Window

local UI, L, Config = ns.UI, ns.L, ns.Config
local C = UI.C
local floor, max, min = math.floor, math.max, math.min

local W, H        = 960, 728
-- Same metrics as Priest Assist 2.0's settings window (Core/Config.lua there):
-- 52 header, 34 tabs, 32 scope line, 52 footer, 16 side padding.
local SIDE        = 16
local HEADER_H    = 52
local TAB_H       = 34
local TABS_Y      = -HEADER_H
local SCOPE_MID   = -(HEADER_H + TAB_H + 16)       -- centre of the scope line
local CONTENT_TOP = -(HEADER_H + TAB_H + 32 + 12)  -- -130
local FOOTER_H    = 52
local CONTENT_W   = W - 2 * SIDE
local SCALE_MIN, SCALE_MAX, SCALE_STEP = 0.6, 1.5, 0.05

Window.barOffset = 0

--------------------------------------------------------------------------------
--  Header
--------------------------------------------------------------------------------
local function BuildHeader(self, f)
    -- Drag handle across the header.
    local drag = CreateFrame("Frame", nil, f)
    drag:SetPoint("TOPLEFT"); drag:SetPoint("TOPRIGHT")
    drag:SetHeight(HEADER_H)
    drag:EnableMouse(true)
    drag:SetScript("OnMouseDown", function(_, b) if b == "LeftButton" then f:StartMoving() end end)
    drag:SetScript("OnMouseUp", function() f:StopMovingOrSizing() end)

    local ring = f:CreateTexture(nil, "ARTWORK")
    ring:SetTexture(UI.MEDIA .. "UI\\circle.tga")
    ring:SetSize(32, 32)
    ring:SetPoint("LEFT", f, "TOPLEFT", SIDE, -HEADER_H / 2)
    local function PaintRing() ring:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end
    PaintRing(); UI.OnAccent(ring, PaintRing)
    local logo = f:CreateTexture(nil, "OVERLAY")
    logo:SetTexture(UI.MEDIA .. "JulsanityUI.tga")
    logo:SetSize(29, 29)
    logo:SetPoint("CENTER", ring, "CENTER")
    if f.CreateMaskTexture then
        local mask = f:CreateMaskTexture()
        mask:SetTexture(UI.MEDIA .. "UI\\circle.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(logo)
        logo:AddMaskTexture(mask)
    end

    local word = UI.Text(f, "JulsanityUI", "accent", 18)
    word:SetPoint("LEFT", ring, "RIGHT", 10, 0)
    local db = UI.Text(f, "DataBars", "text", 18)
    db:SetPoint("LEFT", word, "RIGHT", 5, 0)
    local ver = UI.Text(f, "v" .. (ns.VERSION or "?"), "textDim", 11)
    ver:SetPoint("BOTTOMLEFT", db, "BOTTOMRIGHT", 6, 2)

    -- Profile pill: shows the active profile, opens the Profiles tab.
    local pill = CreateFrame("Button", nil, f)
    pill:SetHeight(22)
    -- Centred on the title line, not on the smaller version text beside it.
    pill:SetPoint("LEFT", db, "RIGHT", 6 + (ver:GetStringWidth() or 30) + 12, 0)
    local dot = pill:CreateTexture(nil, "OVERLAY")
    dot:SetTexture(UI.MEDIA .. "UI\\circle.tga")
    dot:SetSize(7, 7)
    dot:SetPoint("LEFT", 9, 0)
    local function PaintDot() dot:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end
    PaintDot(); UI.OnAccent(dot, PaintDot)
    pill.text = UI.Text(pill, "", "text", 12)
    pill.text:SetPoint("LEFT", dot, "RIGHT", 6, 0)
    local function PaintPill(s) UI.Skin(s, s._hovered and C.bgHover or C.bgWidget, s._hovered and C.accent or C.border) end
    pill:SetScript("OnEnter", function(s) s._hovered = true; PaintPill(s) end)
    pill:SetScript("OnLeave", function(s) s._hovered = false; PaintPill(s) end)
    pill:SetScript("OnClick", function() self:SelectTab("Profiles") end)
    PaintPill(pill)
    UI.AttachTooltip(pill, L["Active Profile"], L["Click to manage profiles."])
    self.profilePill = pill

    -- Close
    local close = CreateFrame("Button", nil, f)
    close:SetSize(28, 28)
    close:SetPoint("RIGHT", f, "TOPRIGHT", -SIDE + 4, -HEADER_H / 2)
    local xl = {}
    for i, a in ipairs({ math.pi / 4, -math.pi / 4 }) do
        local t = UI.Tex(close, "OVERLAY", C.textDim)
        t:SetSize(11, 1.5); t:SetPoint("CENTER"); t:SetRotation(a)
        xl[i] = t
    end
    local function PaintClose(s, on)
        UI.Skin(s, on and C.bgHover or C.bgWidget, C.border)
        local c = on and C.danger or C.textDim
        for _, t in ipairs(xl) do t:SetColorTexture(c[1], c[2], c[3], 1) end
    end
    close:SetScript("OnEnter", function(s) PaintClose(s, true) end)
    close:SetScript("OnLeave", function(s) PaintClose(s, false) end)
    close:SetScript("OnClick", function() f:Hide() end)
    PaintClose(close, false)
    self.closeButton = close

    -- Search
    local search = UI.Input(f, 180, 26, L["Search..."])
    search:SetPoint("RIGHT", close, "LEFT", -8, 0)
    search.editBox:SetScript("OnTextChanged", function(eb)
        local t = eb:GetText() or ""
        search.hint:SetShown(t == "")
        self:Search(t)
    end)
    search.editBox:SetScript("OnEscapePressed", function(eb) eb:SetText(""); eb:ClearFocus(); UI.CloseMenu() end)
    search.editBox:SetScript("OnEnterPressed", function(eb)
        local first = self.searchResults and self.searchResults[1]
        if first then self:GoTo(first.value) end
        eb:ClearFocus()
    end)
    search.editBox:SetScript("OnEditFocusLost", function() UI.Skin(search, C.bgInput, C.border) end)
    search._onPick = function(v) self:GoTo(v) end
    self.search = search

    -- Window scale: one joined control "- 100% +".
    local zoom = CreateFrame("Frame", nil, f)
    zoom:SetSize(100, 26)
    zoom:SetPoint("RIGHT", search, "LEFT", -8, 0)
    UI.Skin(zoom, C.bgInput, C.border)
    local minus = UI.Button(zoom, "-", 26, 20, "ghost")
    minus:SetPoint("LEFT", 3, 0)
    local plus = UI.Button(zoom, "+", 26, 20, "ghost")
    plus:SetPoint("RIGHT", -3, 0)
    zoom.text = UI.Text(zoom, "100%", "text", 12)
    zoom.text:SetPoint("CENTER")
    minus:SetOnClick(function() self:StepScale(-1) end)
    plus:SetOnClick(function() self:StepScale(1) end)
    zoom:EnableMouseWheel(true)
    zoom:SetScript("OnMouseWheel", function(_, d) self:StepScale(d) end)
    UI.AttachTooltip(zoom, L["Window Scale"], L["Size of this window only. The mouse wheel works here too."])
    zoom.minus, zoom.plus = minus, plus
    self.zoom = zoom

    -- Everything clickable in the header sits above the drag handle.
    local lvl = (f:GetFrameLevel() or 1) + 5
    for _, w in ipairs({ pill, close, search, zoom }) do w:SetFrameLevel(lvl) end
    minus:SetFrameLevel(lvl + 1); plus:SetFrameLevel(lvl + 1)
end

--------------------------------------------------------------------------------
--  Footer: bar selector + actions
--------------------------------------------------------------------------------
-- The bar selector is as wide as the bar names need. When all bars do not fit
-- next to the footer buttons, ‹ › arrows appear and it pages one bar at a time.
local SEL_PAD, SEL_GAP, ARROW_W, ADD_W = 3, 2, 22, 26
local BAR_MIN_W, BAR_MAX_W, BAR_TEXT_PAD = 56, 150, 24
local SEL_MAX_W = 560

local function BuildFooter(self, f)
    local line = UI.Tex(f, "ARTWORK", C.separator)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", 1, FOOTER_H)
    line:SetPoint("BOTTOMRIGHT", -1, FOOTER_H)

    local lbl = UI.Text(f, L["Bar"], "textDim", 12)
    lbl:SetPoint("LEFT", f, "BOTTOMLEFT", SIDE, FOOTER_H / 2)

    local sel = CreateFrame("Frame", nil, f)
    sel:SetSize(200, 32)
    sel:SetPoint("LEFT", f, "BOTTOMLEFT", SIDE + 28, FOOTER_H / 2)
    UI.Skin(sel, C.bgInput, C.border)
    sel:EnableMouseWheel(true)
    sel:SetScript("OnMouseWheel", function(_, d) self:PageBars(-d) end)

    local prev = UI.Button(sel, "<", ARROW_W, 26, "ghost")
    prev:SetOnClick(function() self:PageBars(-1) end)
    local nxt = UI.Button(sel, ">", ARROW_W, 26, "ghost")
    nxt:SetOnClick(function() self:PageBars(1) end)
    local add = UI.Button(sel, "+", ADD_W, 26, "ghost")
    add:SetOnClick(function() self:AddBar() end)
    UI.AttachTooltip(add, L["Add bar"], L["Up to 10 bars. Right-click a bar to rename or remove it."])

    -- Unbounded font string for measuring bar names.
    sel.measure = UI.Text(sel, "", "textDim", 12)
    sel.measure:Hide()

    sel.buttons = {}
    for k = 1, (ns.MAX_BARS or 10) do
        local b = CreateFrame("Button", nil, sel)
        b:SetSize(BAR_MIN_W, 26)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b.text = UI.Text(b, "", "textDim", 12)
        b.text:SetPoint("LEFT", 6, 0); b.text:SetPoint("RIGHT", -6, 0)
        b.text:SetJustifyH("CENTER")
        b.text:SetWordWrap(false)
        b:SetScript("OnClick", function(s, button)
            if not s.barIndex then return end
            if button == "RightButton" then
                self:ShowBar(s.barIndex)
                Config.message = (s.barIndex > 2)
                    and L["Rename or remove %s in the Bar card."]:format(Config.BarName(s.barIndex))
                    or L["%s is always there and cannot be removed."]:format(Config.BarName(s.barIndex))
                self:SelectTab("Layout", true)
            else
                self:ShowBar(s.barIndex)
                self:BuildContent()
            end
        end)
        b:SetScript("OnEnter", function(s)
            if s.barIndex and s.barIndex ~= Config.currentBar then s.text:SetColor("text") end
        end)
        b:SetScript("OnLeave", function(s)
            if s.barIndex and s.barIndex ~= Config.currentBar then s.text:SetColor("textDim") end
        end)
        b:Hide()
        sel.buttons[k] = b
    end
    sel.prev, sel.next, sel.add = prev, nxt, add
    self.selector = sel

    self.barCount = UI.Text(f, "", "textDim", 12)
    self.barCount:SetPoint("LEFT", sel, "RIGHT", 10, 0)

    local reset = UI.Button(f, L["Reset Position"], 120, 30)
    reset:SetPoint("RIGHT", f, "BOTTOMRIGHT", -SIDE, FOOTER_H / 2)
    reset:SetOnClick(function()
        local bar = ns.Bars[Config.currentBar]
        if bar then
            ns.Anchor:Reset(bar)
            Config:Say(L["%s is back at its default position."]:format(Config.BarName(Config.currentBar)))
        end
    end)
    local unlock = UI.Button(f, L["Unlock Mode"], 110, 30)
    unlock:SetPoint("RIGHT", reset, "LEFT", -8, 0)
    unlock:SetOnClick(function() f:Hide(); ns.EUI:OpenUnlock() end)
    if not ns.EUI:IsUnlockAvailable() then unlock:Hide() end
    self.resetButton, self.unlockButton = reset, unlock
end

-- Width of each bar's button, from its name.
local function BarWidths(sel)
    local widths, m = {}, sel.measure
    for i = 1, #ns.BARS do
        m:SetText(Config.BarName(i))
        local tw = (m.GetUnboundedStringWidth and m:GetUnboundedStringWidth()) or m:GetStringWidth() or 40
        widths[i] = max(BAR_MIN_W, min(BAR_MAX_W, floor(tw + BAR_TEXT_PAD + 0.5)))
    end
    return widths
end

-- Last bar index that fits when the selector starts at bar `off + 1`.
local function LastFitting(widths, off, room)
    local used, last = 0, off
    for i = off + 1, #widths do
        used = used + widths[i] + SEL_GAP
        if used > room and i > off + 1 then break end
        last = i
    end
    return last
end

-- Room for bar buttons, and whether paging is needed.
local function Layout(widths)
    local all = 0
    for _, w in ipairs(widths) do all = all + w + SEL_GAP end
    local fixed = 2 * SEL_PAD + ADD_W
    if fixed + all <= SEL_MAX_W then return false, all end
    return true, SEL_MAX_W - fixed - 2 * (ARROW_W + SEL_GAP)
end

-- Largest useful offset: the smallest one whose remaining bars all fit.
local function MaxOffset(widths, room)
    local n, used = #widths, 0
    for i = n, 1, -1 do
        used = used + widths[i] + SEL_GAP
        if used > room then return min(i, n - 1) end
    end
    return 0
end

function Window:UpdateSelector()
    local sel = self.selector
    if not sel then return end
    local n = #ns.BARS
    local widths = BarWidths(sel)
    local paging, room = Layout(widths)
    local off = 0
    if paging then off = max(0, min(self.barOffset or 0, MaxOffset(widths, room))) end
    self.barOffset = off
    local last = paging and LastFitting(widths, off, room) or n

    local function Paint(b, on)
        if on then
            UI.Skin(b, C.accent, C.accent, 3)
            b.text:SetColor(C.onAccent)
        else
            UI.Skin(b, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, 3)
            b.text:SetColor("textDim")
        end
    end

    local x = SEL_PAD
    if paging then
        sel.prev:ClearAllPoints()
        sel.prev:SetPoint("LEFT", sel, "LEFT", x, 0)
        sel.prev:Show()
        x = x + ARROW_W + SEL_GAP
    else
        sel.prev:Hide()
    end
    for k, b in ipairs(sel.buttons) do
        local i = off + k
        if i <= last then
            b.barIndex = i
            b.text:SetText(Config.BarName(i))
            b:SetSize(widths[i], 26)
            b:ClearAllPoints()
            b:SetPoint("LEFT", sel, "LEFT", x, 0)
            x = x + widths[i] + SEL_GAP
            Paint(b, i == Config.currentBar)
            b:Show()
        else
            b.barIndex = nil
            b:Hide()
        end
    end
    if paging then
        sel.next:ClearAllPoints()
        sel.next:SetPoint("LEFT", sel, "LEFT", x, 0)
        sel.next:Show()
        x = x + ARROW_W + SEL_GAP
    else
        sel.next:Hide()
    end
    sel.add:ClearAllPoints()
    sel.add:SetPoint("LEFT", sel, "LEFT", x, 0)
    x = x + ADD_W + SEL_PAD
    sel:SetSize(x, 32)

    sel.prev:SetEnabled(off > 0)
    sel.next:SetEnabled(last < n)
    sel.add:SetEnabled(ns.DB:CanAddBar())
    self.selectorPaging, self.selectorLast = paging, last
    self.barCount:SetText(paging and ("%d-%d %s %d"):format(off + 1, last, L["of"], n) or "")
end

function Window:PageBars(dir)
    self.barOffset = (self.barOffset or 0) + dir
    self:UpdateSelector()
end

--- Make bar `i` the one the per-bar pages edit, and scroll it into view.
function Window:ShowBar(i)
    Config.currentBar, Config.currentSlot = i, 1
    Config.confirmRemoveBar, Config.confirmRemoveSlot = nil, nil
    Config.message = nil
    Config:ClampSelection()
    local sel = self.selector
    if sel then
        local widths = BarWidths(sel)
        local paging, room = Layout(widths)
        local off = max(0, min(self.barOffset or 0, i - 1))
        if paging then
            while off < i - 1 and LastFitting(widths, off, room) < i do off = off + 1 end
        else
            off = 0
        end
        self.barOffset = off
    end
    self:UpdateSelector()
end

function Window:AddBar()
    local idx = ns.DB:AddBar()
    if not idx then
        Config:Say(L["10 bars is the limit."])
        return
    end
    self:ShowBar(idx)
    Config.message = L["%s added. Right-click it to rename or remove."]:format(Config.BarName(idx))
    self:BuildContent()
end

--------------------------------------------------------------------------------
--  Scale
--------------------------------------------------------------------------------
function Window:ApplyScale()
    if not self.frame then return end
    local g = ns.General and ns.General()
    local s = (g and g.windowScale) or 1.0
    self.frame:SetScale(s)
    if self.zoom then
        self.zoom.text:SetText(("%d%%"):format(floor(s * 100 + 0.5)))
        self.zoom.minus:SetEnabled(s > SCALE_MIN + 0.001)
        self.zoom.plus:SetEnabled(s < SCALE_MAX - 0.001)
    end
end

function Window:StepScale(dir)
    local g = ns.General()
    local s = (g.windowScale or 1) + dir * SCALE_STEP
    s = tonumber(("%.2f"):format(max(SCALE_MIN, min(SCALE_MAX, s))))
    g.windowScale = s
    UI.CloseMenu()
    self:ApplyScale()
end

--------------------------------------------------------------------------------
--  Tabs + scope line
--------------------------------------------------------------------------------
local TAB_ITEMS
local function TabItems()
    if not TAB_ITEMS then
        TAB_ITEMS = {}
        for _, p in ipairs(Config.PAGES) do TAB_ITEMS[#TAB_ITEMS + 1] = { value = p, text = L[p] } end
    end
    return TAB_ITEMS
end

--- Switch to page `name`. keepMessage leaves a status message set just before.
function Window:SelectTab(name, keepMessage)
    self.activeTab = name
    if not keepMessage then Config.message = nil end
    Config.confirmRemoveBar, Config.confirmRemoveSlot = nil, nil
    if self.tabs then self.tabs:SetValue(name) end
    self:BuildContent()
end

local SCOPE_INFO = {
    General  = "Account-wide: applies to every profile.",
    Profiles = "Profiles hold every bar and its settings.",
    About    = "An independent plugin for EllesmereUI.",
}

function Window:UpdateScope()
    if not self.scopeTitle then return end
    local tab = self.activeTab
    local info
    if Config.PER_BAR[tab] then
        local i = Config.currentBar
        self.scopeTitle:SetText(Config.BarName(i))
        local where = (i == 1) and L["follows the chat width"] or (i == 2) and L["sits under the minimap"] or L["a free-floating bar"]
        info = ("%s: %s  \194\183  %s. %s"):format(L["Profile"], ns.DB:GetActiveName(), where, L["Pick another bar at the bottom left."])
    else
        self.scopeTitle:SetText(L[tab])
        info = L[SCOPE_INFO[tab] or ""]
    end
    if Config.message then
        self.scopeInfo:SetText(Config.message)
        self.scopeInfo:SetColor("accent")
    else
        self.scopeInfo:SetText(info)
        self.scopeInfo:SetColor("textDim")
    end
    if self.profilePill then
        self.profilePill.text:SetText(ns.DB:GetActiveName())
        self.profilePill:SetWidth(self.profilePill.text:GetStringWidth() + 30)
    end
end

--------------------------------------------------------------------------------
--  Construction
--------------------------------------------------------------------------------
function Window:Build()
    if self.frame then return self.frame end
    UI.RefreshAccent()

    local f = CreateFrame("Frame", "JulsanityDataBarConfig", UIParent)
    f:SetSize(W, H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:Hide()
    f:SetScript("OnHide", function() UI.CloseMenu() end)
    UI.Skin(f, C.bg, C.border, 8)
    self.frame = f

    BuildHeader(self, f)

    self.tabs = UI.Segment(f, CONTENT_W, TAB_H, TabItems(), 13)
    self.tabs:SetPoint("TOPLEFT", SIDE, TABS_Y)
    self.tabs:SetOnChange(function(v) self:SelectTab(v) end)

    self.scopeTitle = UI.Text(f, "", "text", 15)
    self.scopeTitle:SetPoint("LEFT", f, "TOPLEFT", SIDE + 4, SCOPE_MID - 2)
    self.scopeInfo = UI.Text(f, "", "textDim", 12)
    self.scopeInfo:SetPoint("LEFT", self.scopeTitle, "RIGHT", 12, 0)
    self.scopeInfo:SetPoint("RIGHT", f, "RIGHT", -SIDE, 0)
    self.scopeInfo:SetJustifyH("LEFT")
    self.scopeInfo:SetWordWrap(false)
    local sep = UI.Tex(f, "ARTWORK", C.separator)
    sep:SetHeight(1)
    sep:SetPoint("TOPLEFT", SIDE, -(HEADER_H + TAB_H + 32))
    sep:SetPoint("TOPRIGHT", -SIDE, -(HEADER_H + TAB_H + 32))

    -- Scrollable content.
    local scroll = CreateFrame("ScrollFrame", nil, f)
    scroll:SetPoint("TOPLEFT", SIDE, CONTENT_TOP)
    scroll:SetPoint("BOTTOMRIGHT", -SIDE, FOOTER_H + 8)
    scroll:EnableMouseWheel(true)
    scroll:SetClipsChildren(true)
    scroll:SetScript("OnMouseWheel", function(s, delta)
        UI.CloseMenu()
        local maxs = s:GetVerticalScrollRange() or 0
        s:SetVerticalScroll(max(0, min(maxs, (s:GetVerticalScroll() or 0) - delta * 50)))
        self:UpdateScrollBar()
    end)
    scroll:SetScript("OnScrollRangeChanged", function() self:UpdateScrollBar() end)
    self.scroll = scroll

    -- Scrollbar in the right margin: drag the thumb, or click the track to
    -- jump there and keep dragging.
    local track = CreateFrame("Frame", nil, f)
    track:SetPoint("TOPRIGHT", f, "TOPRIGHT", -5, CONTENT_TOP)
    track:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -5, FOOTER_H + 8)
    track:SetWidth(6)
    track:SetHitRectInsets(-4, -4, 0, 0)
    track:EnableMouse(true)
    track:SetScript("OnMouseDown", function(_, b)
        if b == "LeftButton" then self:ScrollToCursor(); self:StartScrollDrag() end
    end)
    track:SetScript("OnMouseUp", function() self:StopScrollDrag() end)
    track:Hide()

    local thumb = CreateFrame("Button", nil, track)
    thumb:SetWidth(6)
    thumb:SetHitRectInsets(-4, -4, 0, 0)
    thumb:SetFrameLevel(track:GetFrameLevel() + 1)
    thumb:RegisterForClicks("LeftButtonUp")
    local function PaintThumb()
        local c = (self.scrollDrag and C.accent) or (thumb:IsMouseOver() and C.textDim) or C.textMuted
        UI.Skin(thumb, c, c, 3)
    end
    thumb:SetScript("OnEnter", PaintThumb)
    thumb:SetScript("OnLeave", PaintThumb)
    thumb:SetScript("OnMouseDown", function(_, b) if b == "LeftButton" then self:StartScrollDrag() end end)
    thumb:SetScript("OnMouseUp", function() self:StopScrollDrag() end)
    thumb.Paint = PaintThumb
    PaintThumb()
    UI.OnAccent(thumb, PaintThumb)
    track.thumb = thumb
    self.scrollTrack, self.scrollBar = track, thumb
    f:HookScript("OnHide", function() self:StopScrollDrag() end)

    BuildFooter(self, f)

    self.activeTab = Config.PAGES[1]
    self.tabs:SetValue(self.activeTab)
    tinsert(UISpecialFrames, "JulsanityDataBarConfig")
    return f
end

-- Thumb height and travel for the current scroll range (nil when nothing scrolls).
function Window:ScrollMetrics()
    local s = self.scroll
    local range = s:GetVerticalScrollRange() or 0
    if range <= 1 then return nil end
    local trackH = s:GetHeight() or 1
    local h = max(30, trackH * trackH / (trackH + range))
    return range, trackH, h, max(1, trackH - h)
end

function Window:UpdateScrollBar()
    local s, track, thumb = self.scroll, self.scrollTrack, self.scrollBar
    if not (s and track) then return end
    local range, _, h, travel = self:ScrollMetrics()
    if not range then
        self:StopScrollDrag()
        track:Hide()
        return
    end
    local pos = (s:GetVerticalScroll() or 0) / range
    thumb:SetHeight(h)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOP", track, "TOP", 0, -travel * pos)
    track:Show()
end

local function CursorY(self)
    local _, y = GetCursorPosition()
    return y / (self.frame:GetEffectiveScale() or 1)
end

function Window:SetScrollValue(v)
    local range = self.scroll:GetVerticalScrollRange() or 0
    self.scroll:SetVerticalScroll(max(0, min(range, v)))
    self:UpdateScrollBar()
end

-- Click on the track: centre the thumb on the cursor.
function Window:ScrollToCursor()
    local range, _, h, travel = self:ScrollMetrics()
    local top = self.scrollTrack:GetTop()
    if not (range and top) then return end
    local y = top - CursorY(self) - h / 2
    self:SetScrollValue(range * max(0, min(1, y / travel)))
end

function Window:StartScrollDrag()
    if not self:ScrollMetrics() then return end
    UI.CloseMenu()
    self.scrollDrag = { y = CursorY(self), v = self.scroll:GetVerticalScroll() or 0 }
    self.scrollBar.Paint()
    self.scrollTrack:SetScript("OnUpdate", function()
        if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
            self:StopScrollDrag()
            return
        end
        self:DragScroll()
    end)
end

function Window:DragScroll()
    local d = self.scrollDrag
    if not d then return end
    local range, _, _, travel = self:ScrollMetrics()
    if not range then return end
    self:SetScrollValue(d.v + (d.y - CursorY(self)) * range / travel)
end

function Window:StopScrollDrag()
    if not self.scrollDrag then return end
    self.scrollDrag = nil
    self.scrollTrack:SetScript("OnUpdate", nil)
    self.scrollBar.Paint()
end

--------------------------------------------------------------------------------
--  Content
--------------------------------------------------------------------------------
-- Page frames are not reused: a rebuilt page gets a new child frame and the old
-- one is hidden and dropped, so nothing of the previous bar leaks into the next.
function Window:BuildContent(keepScroll)
    if not self.scroll then return end
    UI.CloseMenu()
    Config:ClampSelection()
    local saved = keepScroll and (self.scroll:GetVerticalScroll() or 0) or 0

    if self.child then self.child:Hide(); self.child:SetParent(nil) end
    local child = CreateFrame("Frame", nil, self.scroll)
    child:SetSize(CONTENT_W, 10)
    self.scroll:SetScrollChild(child)
    self.child = child

    -- Labels of the page, for the search's "go to".
    local found = {}
    UI.SetLabelSink(function(text, frame) found[#found + 1] = { text = text, frame = frame } end)
    UI.BeginPageScope()
    local ok, h = pcall(Config.BuildPage, self.activeTab, child, CONTENT_W)
    UI.EndPageScope()
    UI.SetLabelSink(nil)
    if not ok then
        geterrorhandler()(h)
        h = 40
    end
    child:SetHeight(max(h, 10))

    self:UpdateScope()
    self:UpdateSelector()

    local function apply()
        local maxs = self.scroll:GetVerticalScrollRange() or 0
        self.scroll:SetVerticalScroll(min(saved, maxs))
        self:UpdateScrollBar()
    end
    apply()
    C_Timer.After(0, apply)   -- the scroll range can lag one frame behind

    if self.focusLabel then
        local want = self.focusLabel
        self.focusLabel = nil
        for _, e in ipairs(found) do
            if e.text == want then self:Flash(e.frame); break end
        end
    end
end

-- Scroll `frame` into view and outline it in the accent for a moment.
function Window:Flash(frame)
    if not (frame and self.child) then return end
    local top, ctop = frame:GetTop(), self.child:GetTop()
    if top and ctop then
        local y = max(0, ctop - top - 20)
        local maxs = self.scroll:GetVerticalScrollRange() or 0
        self.scroll:SetVerticalScroll(min(y, maxs))
        self:UpdateScrollBar()
    end
    local glow = self.glow
    if not glow then
        glow = CreateFrame("Frame", nil, self.frame)
        glow:SetFrameLevel(self.frame:GetFrameLevel() + 40)
        self.glow = glow
    end
    glow:ClearAllPoints()
    glow:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 6)
    glow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 6, -6)
    UI.Skin(glow, { 0, 0, 0, 0 }, C.accent, 5)
    glow:Show()
    C_Timer.After(1.6, function() glow:Hide() end)
end

function Window:RebuildCurrent()
    if self.frame and self.frame:IsShown() then self:BuildContent(true) end
end

function Window:IsShown()
    return self.frame and self.frame:IsShown()
end

--------------------------------------------------------------------------------
--  Search: every label of every page, indexed by building each page once into
--  a hidden frame. Picking a result opens its page and outlines the setting.
--------------------------------------------------------------------------------
function Window:BuildIndex()
    local index, seen = {}, {}
    local scratch = CreateFrame("Frame")
    scratch:Hide()
    for _, tab in ipairs(Config.PAGES) do
        local holder = CreateFrame("Frame", nil, scratch)
        holder:SetSize(CONTENT_W, 10)
        UI.SetLabelSink(function(text)
            local key = tab .. "\1" .. text
            if not seen[key] then
                seen[key] = true
                index[#index + 1] = { tab = tab, text = text, lower = text:lower() }
            end
        end)
        UI.BeginScratchScope()
        pcall(Config.BuildPage, tab, holder, CONTENT_W)
        UI.EndPageScope()
        UI.SetLabelSink(nil)
        holder:SetParent(nil)
    end
    self.index = index
    return index
end

function Window:Search(text)
    text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if #text < 2 then UI.CloseMenu(); self.searchResults = nil; return end
    local index = self.index or self:BuildIndex()
    local items = {}
    for i, e in ipairs(index) do
        if e.lower:find(text, 1, true) then
            items[#items + 1] = { value = i, text = ("%s  |cff9aa1ad%s|r"):format(e.text, L[e.tab]) }
            if #items >= 30 then break end
        end
    end
    if #items == 0 then items[1] = { value = 0, text = "|cff9aa1ad" .. L["No setting matches."] .. "|r" } end
    self.searchResults = (#items > 0 and items[1].value ~= 0) and items or nil
    if UI.MenuOwner() == self.search then UI.CloseMenu() end
    UI.OpenMenu(self.search, items, self.search, 320)
end

function Window:GoTo(i)
    local e = self.index and self.index[i]
    if not e then return end
    UI.CloseMenu()
    self.search:SetText("")
    self.search.editBox:ClearFocus()
    self.focusLabel = e.text
    self:SelectTab(e.tab)
end

--------------------------------------------------------------------------------
--  Toggle
--------------------------------------------------------------------------------
function Window:Toggle()
    -- EllesmereUI's popups (rename, import, ...) live in a deferred file.
    if EllesmereUI and EllesmereUI.EnsureLoaded then EllesmereUI:EnsureLoaded() end
    self:Build()
    if self.frame:IsShown() then
        self.frame:Hide()
    else
        if SettingsPanel and SettingsPanel:IsShown() then
            ns.Open("HideUIPanel", SettingsPanel)   -- securecall: never taint Blizzard's UI
        end
        UI.RefreshAccent()
        self.index = nil                            -- labels may have changed
        self:ApplyScale()
        self.tabs:SetValue(self.activeTab)
        self.frame:Show()
        self:BuildContent()
    end
end

-- Repaint the window when EllesmereUI's accent changes.
if ns.Events and ns.MSG then
    ns.Events:Register(ns.MSG.ACCENT_CHANGED, function()
        if Window.frame then UI.RefreshAccent() end
    end)
    ns.Events:Register(ns.MSG.PROFILE_CHANGED, function()
        if Window.frame and Window.frame:IsShown() then
            Config:ClampSelection()
            Window:BuildContent()
        end
    end)
end

--------------------------------------------------------------------------------
--  Blizzard Options -> AddOns registration
--
--  A canvas panel under the game's Settings > AddOns list with a button that
--  opens the options window. /jdbar works as before.
--------------------------------------------------------------------------------
function Window:RegisterCategory()
    if self._category then return end
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
        return
    end

    local panel = CreateFrame("Frame", "JulsanityDataBarOptionsPanel")
    panel.name = "JulsanityUI DataBars"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOP", panel, "TOP", 0, -40)
    title:SetText("|cffad00ffJulsanityUI|r DataBars")

    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    sub:SetPoint("TOP", title, "BOTTOM", 0, -8)
    sub:SetWidth(500)
    sub:SetText(ns.L["ElvUI-style configurable data texts, native to EllesmereUI."])

    local btn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btn:SetSize(260, 32)
    btn:SetPoint("CENTER", panel, "CENTER", 0, 0)
    btn:SetText(ns.L["Open Configuration"])
    btn:SetScript("OnClick", function() ns.Window:Toggle() end)

    local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("TOP", btn, "BOTTOM", 0, -12)
    hint:SetText("|cff808080/jdbar|r")

    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    category.ID = panel.name
    Settings.RegisterAddOnCategory(category)

    self._category = category
    self._categoryPanel = panel
end
