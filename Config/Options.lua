--------------------------------------------------------------------------------
--  Config/Options.lua  -  Option pages of the 2.0 options window
--
--  Six pages, each built from rounded cards in two columns (Config/UI.lua):
--    General     account-wide: minimap button, accent, the list of bars
--    Layout      per bar: size, spacing, the bar itself, direction
--    Appearance  per bar: font, background, corners, border, separators, fade
--    DataTexts   per bar: slot list (drag to reorder) + the chosen slot's options
--    Profiles    profile switching, import/export, debug
--    About       plugin disclaimer, links, changelog
--
--  The per-bar pages edit Config.currentBar, which the bar selector in the
--  window's footer sets. Pages are rebuilt from scratch whenever something
--  structural changes (Config:RefreshOpen); sliders only write values.
--------------------------------------------------------------------------------
local _, ns = ...
local Config = ns.Config
local L   = ns.L
local MSG = ns.MSG
local UI  = ns.UI

local floor, max, min = math.floor, math.max, math.min

Config.PAGES = { "General", "Layout", "Appearance", "DataTexts", "Profiles", "About" }
Config.currentBar  = Config.currentBar or 1
Config.currentSlot = Config.currentSlot or 1

local function cfg() return ns.BarCfg(Config.currentBar) end
local function Fire(m) ns.Events:Fire(m) end

--- Rebuild whichever page is open (keeps the scroll position).
function Config:RefreshOpen()
    if ns.Window and ns.Window.IsShown and ns.Window:IsShown() then
        ns.Window:RebuildCurrent()
    end
end

--- Show a short message in the window's scope line, then rebuild.
function Config:Say(text)
    Config.message = text
    Config:RefreshOpen()
end

--- Keep the bar / slot selection inside what exists.
function Config:ClampSelection()
    local count = #ns.BARS
    if Config.currentBar > count then Config.currentBar = count end
    if Config.currentBar < 1 then Config.currentBar = 1 end
    local c = cfg()
    local n = (c and c.behavior.numSlots) or 1
    if Config.currentSlot > n then Config.currentSlot = n end
    if Config.currentSlot < 1 then Config.currentSlot = 1 end
end

local function BarName(i)
    local def = ns.BARS[i]
    return def and (L[def.label] or def.label) or ("Bar " .. tostring(i))
end
Config.BarName = BarName

-- { {value=, text=}, ... } from a values map and an order list.
local function Items(values, order)
    local t = {}
    if not order then
        order = {}
        for k in pairs(values) do order[#order + 1] = k end
        table.sort(order, function(a, b) return tostring(values[a]) < tostring(values[b]) end)
    end
    for _, k in ipairs(order) do t[#t + 1] = { value = k, text = L[values[k]] or values[k] } end
    return t
end

local function Color(t, dr, dg, db, da)
    if type(t) ~= "table" then return dr, dg, db, da end
    return t[1] or dr, t[2] or dg, t[3] or db, t[4] or da
end

--------------------------------------------------------------------------------
--  General
--------------------------------------------------------------------------------
local function BuildGeneral(parent, width)
    local cols = UI.Columns(parent, width)
    local g = ns.General()

    local card = cols:Card(1, L["General"])
    card:Check(L["Show minimap button"],
        function() return not (g.minimap and g.minimap.hide) end,
        function(v)
            g.minimap = g.minimap or {}
            g.minimap.hide = not v
            if ns.MinimapButton and ns.MinimapButton.ApplyShown then ns.MinimapButton:ApplyShown() end
        end)
    card:Check(L["Use the EllesmereUI accent colour"],
        function() return g.useAccent ~= false end,
        function(v) g.useAccent = v; UI.RefreshAccent() end)
    card:Hint(L["Off: this window uses plain white instead. The bars keep their own colours."])
    cols:Add(card)

    card = cols:Card(1, L["Moving bars"])
    card:Hint(L["Use Unlock Mode at the bottom right to drag bars around. While Auto Size is on, the Main bar follows the chat width and the Minimap bar sits under the minimap."], "text", 12)
    cols:Add(card)

    card = cols:Card(2, L["Your bars"])
    for i = 1, #ns.BARS do
        local c = ns.BarCfg(i)
        local row = CreateFrame("Frame", nil, card.frame)
        row:SetSize(card.inner, 26)
        local chk = UI.Check(row, BarName(i), card.inner - 140)
        chk:SetPoint("LEFT", 0, 0)
        chk:SetChecked(c.enabled ~= false)
        chk:SetOnChange(function(v) c.enabled = v; Fire(MSG.VISIBILITY_CHANGED) end)
        local count = UI.Text(row, ("%d %s"):format(c.behavior.numSlots or 0, L["DataTexts"]), "textDim", 12)
        count:SetPoint("RIGHT", row, "RIGHT", -68, 0)
        local edit = UI.Button(row, L["Edit"], 58, 24)
        edit:SetPoint("RIGHT", 0, 0)
        edit:SetOnClick(function()
            Config.currentBar, Config.currentSlot = i, 1
            ns.Window:ShowBar(i)
            ns.Window:SelectTab("Layout")
        end)
        row.check, row.edit = chk, edit
        card:Place(row, 26)
    end
    if ns.DB:CanAddBar() then
        card:Button(L["+ Add bar"], function() ns.Window:AddBar() end, "dashed")
    end
    cols:Add(card)
    return cols:Height()
end

--------------------------------------------------------------------------------
--  Layout
--------------------------------------------------------------------------------
local function BuildLayout(parent, width)
    local cols = UI.Columns(parent, width)
    local c = cfg()
    local Lc = c.layout
    local WIDTH_MAX = max(1200, floor((UIParent and UIParent:GetWidth()) or 1200))

    local card = cols:Card(1, L["Size"])
    card:Info(L["Auto Size makes the Main bar as wide as the chat window and the Minimap bar as wide as the minimap. Bars you add fit their content. Width Offset is added on top, e.g. to cover a skin border."])
    card:Check(L["Auto Size"], function() return Lc.autoSize end,
        function(v) Lc.autoSize = v; Fire(MSG.LAYOUT_CHANGED); Config:RefreshOpen() end)
    local widthSlider = card:Slider(L["Width"], 60, WIDTH_MAX, 1, function() return Lc.width end,
        function(v) Lc.width = v; Fire(MSG.LAYOUT_CHANGED) end)
    widthSlider:SetEnabled(not Lc.autoSize)
    card:Slider(L["Width Offset"], -100, 300, 1, function() return Lc.widthOffset or 0 end,
        function(v) Lc.widthOffset = v; Fire(MSG.LAYOUT_CHANGED) end)
    card:Slider(L["Height"], 8, 80, 1, function() return Lc.height end,
        function(v) Lc.height = v; Fire(MSG.LAYOUT_CHANGED) end)
    cols:Add(card)

    card = cols:Card(1, L["Spacing"])
    card:Slider(L["Padding"], 0, 15, 1, function() return Lc.padding end,
        function(v) Lc.padding = v; Fire(MSG.LAYOUT_CHANGED) end)
    card:Slider(L["Spacing"], 0, 40, 1, function() return Lc.spacing end,
        function(v) Lc.spacing = v; Fire(MSG.LAYOUT_CHANGED) end)
    cols:Add(card)

    card = cols:Card(2, L["Bar"])
    card:Check(L["Enabled"], function() return c.enabled ~= false end,
        function(v) c.enabled = v; Fire(MSG.VISIBILITY_CHANGED) end)
    -- Moving and snapping happen in EllesmereUI's Unlock Mode, which owns the
    -- bars' anchors; behavior.lockPosition / behavior.snap stay in the saved
    -- variables for old profiles but nothing reads them, so no switch for them.
    card:Hint(L["Move bars and snap them to other frames in Unlock Mode (bottom right)."])
    card:Separator()
    local idx = Config.currentBar
    if idx > 2 then
        card:InlineInput(L["Name"], function() return BarName(idx) end, function(text)
            text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if text ~= "" and text ~= BarName(idx) and ns.DB:RenameBar(idx, text) then
                Config:Say(L["Bar renamed."])
            end
        end, nil, 200)
        local confirming = Config.confirmRemoveBar == idx
        local rm = card:Button(confirming and L["Click again to remove"] or L["Remove bar"], function()
            if Config.confirmRemoveBar ~= idx then
                Config.confirmRemoveBar = idx
                Config:RefreshOpen()
                return
            end
            local name = BarName(idx)
            Config.confirmRemoveBar = nil
            ns.DB:RemoveBar(idx)
            Config.currentBar, Config.currentSlot = max(1, idx - 1), 1
            Config:ClampSelection()
            Config:Say(L["%s removed."]:format(name))
        end, "danger")
        if confirming then rm:SetEdge(UI.C.danger) end
    else
        card:Hint(L["Main and Minimap are always there. Bars you add can be renamed and removed here."])
    end
    cols:Add(card)

    card = cols:Card(2, L["Direction"])
    card:InlineDropdown(L["Orientation"], {
            { value = "HORIZONTAL", text = L["Horizontal"] }, { value = "VERTICAL", text = L["Vertical"] } },
        function() return Lc.orientation end,
        function(v)
            Lc.orientation = v
            -- Keep the growth direction valid for the new orientation.
            if v == "VERTICAL" and (Lc.growth == "LEFT" or Lc.growth == "RIGHT") then Lc.growth = "DOWN" end
            if v == "HORIZONTAL" and (Lc.growth == "UP" or Lc.growth == "DOWN") then Lc.growth = "RIGHT" end
            Fire(MSG.LAYOUT_CHANGED); Config:RefreshOpen()
        end)
    local growth = (Lc.orientation == "VERTICAL")
        and { { value = "DOWN", text = L["Down"] }, { value = "UP", text = L["Up"] } }
        or  { { value = "RIGHT", text = L["Right"] }, { value = "LEFT", text = L["Left"] } }
    card:InlineDropdown(L["Growth Direction"], growth, function() return Lc.growth end,
        function(v) Lc.growth = v; Fire(MSG.LAYOUT_CHANGED) end)
    cols:Add(card)
    return cols:Height()
end

--------------------------------------------------------------------------------
--  Appearance
--------------------------------------------------------------------------------
local CORNERS = {
    { value = "SQUARE", text = L["Square"] }, { value = "R3", text = "3" },
    { value = "R5", text = "5" }, { value = "R8", text = "8" }, { value = "CUSTOM", text = L["Custom"] },
}

local function BuildAppearance(parent, width)
    local cols = UI.Columns(parent, width)
    local A = cfg().appearance

    -- Font
    local card = cols:Card(1, L["Font"])
    local fv, fo = ns.EUI:GetFontList()
    card:Dropdown(L["Font"], Items(fv, fo), function() return A.font or "" end,
        function(v) A.font = (v ~= "" and v) or nil; Fire(MSG.FONT_CHANGED) end)
    card:InlineDropdown(L["Font Outline"], {
            { value = "NONE", text = L["None"] }, { value = "OUTLINE", text = L["Outline"] },
            { value = "THICKOUTLINE", text = L["Thick Outline"] } },
        function() return A.fontOutline or "NONE" end,
        function(v) A.fontOutline = v; Fire(MSG.FONT_CHANGED) end)
    card:Slider(L["Font Size"], 6, 30, 1, function() return A.fontSize end,
        function(v) A.fontSize = v; Fire(MSG.FONT_CHANGED) end)
    card:Check(L["Use a custom text colour"], function() return A.useCustomTextColor end,
        function(v) A.useCustomTextColor = v; Fire(MSG.FONT_CHANGED); Fire(MSG.VALUES_CHANGED); Config:RefreshOpen() end)
    local tc = card:Swatch(L["Text Color"], function() return Color(A.textColor, 1, 1, 1, 0.9) end,
        function(r, g, b, a)
            A.textColor = { r, g, b, a }
            Fire(MSG.FONT_CHANGED); Fire(MSG.VALUES_CHANGED)
        end, true)
    tc:SetEnabled(A.useCustomTextColor and true or false)
    cols:Add(card)

    -- Background
    card = cols:Card(1, L["Background"])
    local tv, to = ns.EUI:GetStatusbarList()
    card:Dropdown(L["Background Texture"], Items(tv, to), function() return A.bgTexture or "" end,
        function(v) A.bgTexture = (v ~= "" and v) or nil; Fire(MSG.APPEARANCE_CHANGED); Config:RefreshOpen() end)
    card:Swatch(L["Background Color"], function() return Color(A.bgColor, 0.03, 0.045, 0.05, 0.9) end,
        function(r, g, b, a) A.bgColor = { r, g, b, a }; Fire(MSG.APPEARANCE_CHANGED) end, true)
    card:Slider(L["Bar opacity"], 0, 1, 0.05, function() return A.alpha or 1 end,
        function(v) A.alpha = v; Fire(MSG.APPEARANCE_CHANGED); Fire(MSG.VISIBILITY_CHANGED) end, "%")
    if A.bgTexture and ns.Renderer.CornerRadius(A) > 0 then
        card:Hint(L["Textures only show with Square corners; rounded bars use the background colour."], "danger")
    end
    cols:Add(card)

    -- Corners
    card = cols:Card(1, L["Corners"])
    local seg = UI.Segment(card.frame, card.inner, 30, CORNERS)
    seg:SetValue(A.cornerStyle or "SQUARE")
    seg:SetOnChange(function(v) A.cornerStyle = v; Fire(MSG.APPEARANCE_CHANGED); Config:RefreshOpen() end)
    card:Place(seg, 30)
    if A.cornerStyle == "CUSTOM" then
        card:Slider(L["Radius"], 1, ns.Renderer.MAX_RADIUS, 1, function() return A.cornerRadius or 6 end,
            function(v) A.cornerRadius = v; Fire(MSG.APPEARANCE_CHANGED) end, "%d px")
    end
    card:Hint(L["A radius larger than half the bar's height is reduced to fit."])
    cols:Add(card)

    -- Border & Shadow
    card = cols:Card(2, L["Border & Shadow"])
    card:Check(L["Border"], function() return A.border end,
        function(v) A.border = v; Fire(MSG.APPEARANCE_CHANGED); Config:RefreshOpen() end)
    local bs = card:Slider(L["Border Size"], 1, 6, 1, function() return A.borderSize or 1 end,
        function(v) A.borderSize = v; Fire(MSG.APPEARANCE_CHANGED) end)
    bs:SetEnabled(A.border and true or false)
    local bc = card:Swatch(L["Border Color"], function() return Color(A.borderColor, 0, 0, 0, 1) end,
        function(r, g, b, a) A.borderColor = { r, g, b, a }; Fire(MSG.APPEARANCE_CHANGED) end, true)
    bc:SetEnabled(A.border and true or false)
    card:Check(L["Shadow"], function() return A.shadow end,
        function(v) A.shadow = v; Fire(MSG.APPEARANCE_CHANGED) end)
    cols:Add(card)

    -- Separators
    card = cols:Card(2, L["Separators"])
    card:Check(L["Lines between DataTexts"], function() return A.showSeparators end,
        function(v) A.showSeparators = v; Fire(MSG.LAYOUT_CHANGED); Config:RefreshOpen() end)
    local ua = card:Check(L["Use the accent colour"], function() return A.separatorUseAccent ~= false end,
        function(v) A.separatorUseAccent = v; Fire(MSG.LAYOUT_CHANGED); Config:RefreshOpen() end)
    ua:SetEnabled(A.showSeparators and true or false)
    local sc = card:Swatch(L["Separator Color"], function() return Color(A.separatorColor, 0.5, 0.5, 0.5, 0.6) end,
        function(r, g, b, a) A.separatorColor = { r, g, b, a }; Fire(MSG.LAYOUT_CHANGED) end, true)
    sc:SetEnabled(A.showSeparators and A.separatorUseAccent == false)
    cols:Add(card)

    -- Auto Hide
    card = cols:Card(2, L["Auto Hide"])
    card:Check(L["Fade until mouseover"], function() return A.mouseoverFade end,
        function(v) A.mouseoverFade = v; Fire(MSG.VISIBILITY_CHANGED); Config:RefreshOpen() end)
    local fa = card:Slider(L["Faded Alpha"], 0, 1, 0.05, function() return A.fadeAlpha or 0 end,
        function(v) A.fadeAlpha = v; Fire(MSG.VISIBILITY_CHANGED) end, "%")
    fa:SetEnabled(A.mouseoverFade and true or false)
    card:Check(L["Hide in combat"], function() return A.autoHide end,
        function(v) A.autoHide = v; Fire(MSG.VISIBILITY_CHANGED) end)
    cols:Add(card)
    return cols:Height()
end

--------------------------------------------------------------------------------
--  DataTexts
--------------------------------------------------------------------------------
local SLOT_H, SLOT_GAP = 30, 5

-- One option of the chosen slot's datatext, as a row in `card`.
local function SlotOption(card, c, idx, opt)
    c.behavior.slotOptions = c.behavior.slotOptions or {}
    local label = L[opt.label] or opt.label
    local function getv()
        local so = c.behavior.slotOptions[idx]
        local v = so and so[opt.key]
        if v == nil then return opt.default end
        return v
    end
    local function setv(v)
        c.behavior.slotOptions[idx] = c.behavior.slotOptions[idx] or {}
        c.behavior.slotOptions[idx][opt.key] = v
        Fire(MSG.VALUES_CHANGED)
    end
    if opt.type == "toggle" then
        card:Check(label, getv, setv)
    elseif opt.type == "dropdown" then
        card:InlineDropdown(label, Items(opt.values, opt.order), getv, setv)
    elseif opt.type == "slider" then
        card:Slider(label, opt.min or 0, opt.max or 100, opt.step or 1, getv, setv)
    elseif opt.type == "input" then
        local cur = getv()
        card:InlineInput(label, function() return cur ~= nil and tostring(cur) or "" end, function(text)
            local v = text
            if opt.numeric then
                local t = tostring(text or ""):gsub("%s+", "")
                if t == "" then v = nil
                else
                    v = tonumber(t)
                    if not v then Config:Say(L["Please enter a number."]); return end
                end
            else
                v = (v or ""):gsub("^%s+", ""):gsub("%s+$", "")
                if v == "" then v = nil end
            end
            if v == getv() then return end
            setv(v)
            Config:RefreshOpen()
        end, opt.describe and opt.describe(nil) or nil)
        local shown = opt.describe and opt.describe(cur)
        local help = opt.help and (L[opt.help] or opt.help)
        if shown and shown ~= "" then card:Hint(L["Tracking: %s"]:format(shown), "accent") end
        if help then card:Hint(help) end
    end
end

-- Where a drag at screen height `y` would drop, as a slot index.
local function DropIndex(rows, y)
    local first = rows[1]
    local top = first and first:GetTop()
    if not top then return nil end
    local i = floor((top - y) / (SLOT_H + SLOT_GAP)) + 1
    return max(1, min(#rows, i))
end

local function BuildDataTexts(parent, width)
    Config:ClampSelection()
    local cols = UI.Columns(parent, width)
    local bi = Config.currentBar
    local c = cfg()
    local n = min(c.behavior.numSlots or 1, ns.DB.MAX_SLOTS)
    local sel = Config.currentSlot
    local C = UI.C

    -- Left: the slot list ----------------------------------------------------
    local card = cols:Card(1, L["Slots"])
    local tip = UI.Text(card.frame, L["Drag to reorder, click to set up"], "textDim", 12)
    tip:SetPoint("RIGHT", card.frame, "TOPRIGHT", -14, -21)

    local rows = {}
    local line = UI.Tex(card.frame, "OVERLAY")
    line:SetHeight(2)
    line:Hide()
    local function PaintLine() line:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1) end
    PaintLine()
    UI.OnAccent(line, PaintLine)

    local drag = {}
    local function ShowLine(to)
        local from = drag.from
        if not to or to == from then line:Hide(); return end
        local r = rows[to]
        line:ClearAllPoints()
        if to < from then
            line:SetPoint("BOTTOMLEFT", r, "TOPLEFT", 0, 2); line:SetPoint("BOTTOMRIGHT", r, "TOPRIGHT", 0, 2)
        else
            line:SetPoint("TOPLEFT", r, "BOTTOMLEFT", 0, -2); line:SetPoint("TOPRIGHT", r, "BOTTOMRIGHT", 0, -2)
        end
        line:Show()
    end

    local function Drop(from, to)
        local name = c.behavior.slots[from] or "None"
        if not ns.DB:MoveSlot(bi, from, to) then return end
        -- The selection follows the slot it was on.
        local s = Config.currentSlot
        if s == from then s = to
        elseif from < s and s <= to then s = s - 1
        elseif to <= s and s < from then s = s + 1 end
        Config.currentSlot = s
        Config.confirmRemoveSlot = nil
        local spec = ns.DataTexts[name]
        Config:Say(L["%s moved to position %d."]:format(spec and (L[spec.label] or spec.label) or L["Empty slot"], to))
    end

    for i = 1, n do
        local name = c.behavior.slots[i] or "None"
        local spec = ns.DataTexts[name]
        local row = CreateFrame("Button", nil, card.frame)
        row:SetSize(card.inner, SLOT_H)
        row.index = i
        local function Paint(self)
            local on = (i == sel)
            UI.Skin(self, (on or self._hovered) and C.bgHover or C.bgWidget, on and C.accent or C.border)
        end
        Paint(row)
        UI.OnAccent(row, Paint)

        -- Grip: 2x3 dots.
        for d = 0, 5 do
            local dot = row:CreateTexture(nil, "ARTWORK")
            dot:SetTexture(UI.MEDIA .. "UI\\circle.tga")
            dot:SetSize(3, 3)
            dot:SetVertexColor(C.textMuted[1], C.textMuted[2], C.textMuted[3], 1)
            dot:SetPoint("LEFT", row, "LEFT", 10 + (d % 2) * 5, (1 - floor(d / 2)) * 5)
        end
        local num = UI.Text(row, tostring(i), "textDim", 12)
        num:SetPoint("LEFT", 28, 0)
        local nm = UI.Text(row, spec and (L[spec.label] or spec.label) or L["Empty slot"], spec and "text" or "textMuted", 13)
        nm:SetPoint("LEFT", 48, 0)
        nm:SetWordWrap(false)
        local cat = UI.Text(row, spec and (L[spec.category] or spec.category) or "", "textDim", 12)
        cat:SetPoint("RIGHT", -10, 0)
        nm:SetPoint("RIGHT", cat, "LEFT", -8, 0)
        nm:SetJustifyH("LEFT")

        row:SetScript("OnEnter", function(self) self._hovered = true; Paint(self) end)
        row:SetScript("OnLeave", function(self) self._hovered = false; Paint(self) end)
        row:SetScript("OnMouseDown", function(self, button)
            if button ~= "LeftButton" then return end
            local _, y = GetCursorPosition()
            local scale = self:GetEffectiveScale() or 1
            drag.from, drag.startY, drag.active, drag.to = i, y / scale, false, i
            self:SetScript("OnUpdate", function(s)
                local _, cy = GetCursorPosition()
                cy = cy / scale
                if not drag.active and math.abs(cy - drag.startY) > 4 then
                    drag.active = true
                    s:SetAlpha(0.4)
                end
                if drag.active then
                    drag.to = DropIndex(rows, cy)
                    ShowLine(drag.to)
                end
            end)
        end)
        row:SetScript("OnMouseUp", function(self, button)
            self:SetScript("OnUpdate", nil)
            if button ~= "LeftButton" then return end
            self:SetAlpha(1)
            line:Hide()
            if drag.active then
                drag.active = false
                if drag.to and drag.to ~= i then Drop(i, drag.to) end
            elseif Config.currentSlot ~= i then
                Config.currentSlot = i
                Config.confirmRemoveSlot = nil
                Config:RefreshOpen()
            end
        end)
        row:SetScript("OnHide", function(self)
            self:SetScript("OnUpdate", nil)
            self:SetAlpha(1)
        end)
        rows[i] = row
        card:Place(row, SLOT_H)
        card:Gap(SLOT_GAP - 12)   -- rows sit closer than the card's default gap
    end
    card:Gap(12 - SLOT_GAP)
    local add = card:Button(L["+ Add DataText"], function()
        local idx = ns.DB:AddSlot(bi)
        if idx then
            Config.currentSlot = idx
            Config.confirmRemoveSlot = nil
            Config:Say(L["Slot %d added. Pick its DataText on the right."]:format(idx))
        end
    end, "dashed")
    add:SetEnabled(n < ns.DB.MAX_SLOTS)
    Config.slotRows = rows      -- for the test harness
    cols:Add(card)

    -- Right: the chosen slot -------------------------------------------------
    local name = c.behavior.slots[sel] or "None"
    local spec = ns.DataTexts[name]
    card = cols:Card(2, L["Slot %d"]:format(sel) .. "  \194\183  " .. (spec and (L[spec.label] or spec.label) or L["Empty slot"]))
    card:Info(L["Hover this DataText on the bar for its tooltip. Clicking it opens the matching game window where there is one."])
    local values, order = ns.Registry:GetDropdownData()
    card:Dropdown(L["DataText"], Items(values, order), function() return name end, function(v)
        c.behavior.slots[sel] = v
        Fire(MSG.SLOTS_CHANGED)
        Config:RefreshOpen()
    end)
    if spec and spec.options and #spec.options > 0 then
        for _, opt in ipairs(spec.options) do SlotOption(card, c, sel, opt) end
    else
        card:Hint(spec and L["This DataText has no settings of its own."] or L["Pick a DataText for this slot."])
    end
    card:Separator()
    local confirming = Config.confirmRemoveSlot == sel
    local rm = card:Button(n <= 1 and L["A bar needs at least one DataText"]
            or (confirming and L["Click again to remove %s"]:format(spec and (L[spec.label] or spec.label) or L["Empty slot"]))
            or L["Remove slot %d"]:format(sel),
        function()
            if n <= 1 then return end
            if Config.confirmRemoveSlot ~= sel then
                Config.confirmRemoveSlot = sel
                Config:RefreshOpen()
                return
            end
            Config.confirmRemoveSlot = nil
            local label = spec and (L[spec.label] or spec.label) or L["Empty slot"]
            if ns.DB:RemoveSlot(bi, sel) then
                Config.currentSlot = max(1, sel - 1)
                Config:Say(L["%s removed from %s."]:format(label, BarName(bi)))
            end
        end, "danger")
    rm:SetEnabled(n > 1)
    if confirming then rm:SetEdge(C.danger) end
    cols:Add(card)

    card = cols:Card(2, L["All DataTexts on this bar"])
    card:Check(L["Hide prefixes (Dur, ilvl, M+ ...)"], function() return c.appearance.hidePrefix end,
        function(v) c.appearance.hidePrefix = v; Fire(MSG.VALUES_CHANGED) end)
    cols:Add(card)
    return cols:Height()
end

--------------------------------------------------------------------------------
--  Profiles
--------------------------------------------------------------------------------
local function BuildProfiles(parent, width)
    local cols = UI.Columns(parent, width)
    local adv = ns.Cfg().advanced

    local card = cols:Card(1, L["Profile"])
    local names = ns.DB:GetProfileNames()
    local items = {}
    for _, nm in ipairs(names) do items[#items + 1] = { value = nm, text = nm } end
    card:Dropdown(L["Active Profile"], items, function() return ns.DB:GetActiveName() end,
        function(v) ns.Profiles:Switch(v) end)
    card:Buttons({
        { L["New"],    function() ns.Profiles:New() end },
        { L["Copy"],   function() ns.Profiles:Copy() end },
        { L["Delete"], function() ns.Profiles:Delete() end },
        { L["Reset"],  function() ns.Profiles:ResetActive() end },
    }, 2)
    cols:Add(card)

    card = cols:Card(1, L["Import / Export"])
    card:Hint(L["Share a profile as a text string, or load one somebody gave you."])
    card:Buttons({
        { L["Import Profile"], function() ns.Profiles:Import() end },
        { L["Export Profile"], function() ns.Profiles:Export() end },
    }, 2)
    cols:Add(card)

    card = cols:Card(2, L["Advanced"])
    card:Check(L["Debug Mode"], function() return adv.debug end,
        function(v) adv.debug = v; ns.Debug.SetEnabled(v) end)
    card:Hint(L["Writes what the addon does to a log. /jdbar debug dump prints it."])
    card:Button(L["Reload UI"], function() ReloadUI() end)
    cols:Add(card)
    return cols:Height()
end

--------------------------------------------------------------------------------
--  About
--------------------------------------------------------------------------------
local GITHUB_URL     = "https://github.com/JulianBru/JulsanityUI-DataBars/issues"
local CURSEFORGE_URL = "https://www.curseforge.com/wow/addons/julsanityui-databars/comments"

-- Changelog shown by the Changelog button (keep in sync with CHANGELOG.md).
local CHANGELOG_TEXT = table.concat({
    "|cffad00ffVersion 2.0.0|r",
    "- New options window in the rounded look of Priest Assist 2.0: six tabs, two",
    "  columns of cards, the bar selector at the bottom (sized to the bar names,",
    "  with arrows and the mouse wheel when they do not fit), a draggable",
    "  scrollbar and the window scale in the header.",
    "- The window's accent follows EllesmereUI. Switch it off under General for",
    "  plain white.",
    "- DataTexts tab: a list of slots on the left (drag to reorder, + to add) and the",
    "  chosen slot's settings on the right. Removing a slot asks for a second click.",
    "- New: rounded corners for the bars (Square, 3, 5, 8 or a custom radius).",
    "- New: the Gold tooltip shows the current WoW Token price (can be turned off).",
    "- Behavior is now called DataTexts and Advanced is now called Profiles.",
    "",
    "|cffad00ffVersion 1.10.3|r",
    "- Fixed the remaining 'action blocked' error in Mythic+ and raids. Group",
    "  roster updates are now processed outside Blizzard's own raid UI handling.",
    "",
    "|cffad00ffVersion 1.10.2|r",
    "- Fixed 'action blocked' errors that could show up later in a Mythic+ run or",
    "  raid after clicking a datatext that opens a Blizzard panel (Friends, Guild,",
    "  Character, Talents, ...). Those panels are now opened safely.",
    "",
    "|cffad00ffVersion 1.10.1|r",
    "- Fixed a Lua error that could spam during boss fights on the Secondary Stats",
    "  and Movement Speed datatexts. In combat the 12.x client hides some stats",
    "  from addons; those datatexts now keep showing the last readable value.",
    "",
    "|cffad00ffVersion 1.10|r",
    "- The Currency datatext can now track ANY currency: pick it for a slot and",
    "  enter the currency's ID in the new 'Currency ID' field. Leave it empty to",
    "  keep using the first currency tracked in your backpack.",
    "- New options: Show Icon, Display (value / value+max / percent) and Short",
    "  Numbers. The Currency tooltip shows the cap, this week's earnings, whether",
    "  the currency is account-wide, and its ID.",
    "",
    "|cffad00ffVersion 1.9|r",
    "- Up to 10 bars: Main + Minimap plus up to 8 extra, each fully independent,",
    "  with Add, Rename and Remove.",
    "",
    "|cffad00ffVersion 1.8|r",
    "- General tab (Window Scale, Minimap Button), LibDataBroker launcher, and the",
    "  PvP, Talent Loadout, Secondary Stats, Currency, Equipment Set, Warband Bank",
    "  and Guild Bank datatexts.",
    "",
    "|cffad00ffVersion 1.7|r",
    "- Per-datatext options, the Addons datatext, live tooltips and French,",
    "  Spanish, Italian and Portuguese (BR) translations.",
    "",
    "|cffad00ffEarlier|r",
    "- 1.6 About tab, separators, Hide Prefixes, Unlock Mode button.",
    "- 1.5 Options > AddOns entry.  1.4 background textures.",
    "- 1.3 the Minimap bar.  1.2 account-wide Gold tooltip.",
    "- 1.1 Difficulty and Loot Spec.  1.0 first release.",
}, "\n")

-- A rounded popup window with a title and a close button at the bottom.
local function Popup(name, w, h, title)
    local C = UI.C
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(w, h)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() f:StartMoving() end)
    f:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    UI.Skin(f, C.bg, C.border, 8)
    local t = UI.Text(f, title, "text", 14)
    t:SetPoint("TOP", 0, -16)
    local close = UI.Button(f, CLOSE or L["Close"], 100, 24)
    close:SetPoint("BOTTOM", 0, 14)
    close:SetOnClick(function() f:Hide() end)
    if UISpecialFrames then tinsert(UISpecialFrames, name) end
    return f
end

local linkPopup
local function ShowLinkPopup(url)
    if not linkPopup then
        linkPopup = Popup("JulsanityDataBarLinkPopup", 460, 124, L["Copy the link (Ctrl+C), then close."])
        local box = UI.Input(linkPopup, 424, 26)
        box:SetPoint("TOP", 0, -44)
        local eb = box.editBox
        eb:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        eb:SetScript("OnTextChanged", function(self, user)
            if user and self:GetText() ~= linkPopup.url then self:SetText(linkPopup.url); self:HighlightText() end
        end)
        eb:SetScript("OnEnterPressed", function() linkPopup:Hide() end)
        eb:SetScript("OnEscapePressed", function() linkPopup:Hide() end)
        linkPopup.box = box
    end
    linkPopup.url = url
    linkPopup.box.editBox:SetText(url)
    linkPopup.box.hint:Hide()
    linkPopup:Show()
    linkPopup.box.editBox:SetFocus()
    linkPopup.box.editBox:HighlightText()
end

local changelogPopup
local function ShowChangelogPopup()
    if not changelogPopup then
        changelogPopup = Popup("JulsanityDataBarChangelog", 540, 460, L["Changelog"])
        local scroll = CreateFrame("ScrollFrame", nil, changelogPopup)
        scroll:SetPoint("TOPLEFT", 18, -44)
        scroll:SetPoint("BOTTOMRIGHT", -18, 50)
        scroll:EnableMouseWheel(true)
        scroll:SetClipsChildren(true)
        local child = CreateFrame("Frame", nil, scroll)
        child:SetSize(504, 10)
        scroll:SetScrollChild(child)
        local fs = UI.Text(child, CHANGELOG_TEXT, "text", 12)
        fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
        fs:SetSpacing(3)
        fs:SetWidth(498)
        fs:SetPoint("TOPLEFT", 2, -2)
        child:SetHeight((fs:GetStringHeight() or 100) + 12)
        scroll:SetScript("OnMouseWheel", function(sf, delta)
            local maxs = sf:GetVerticalScrollRange() or 0
            sf:SetVerticalScroll(max(0, min(maxs, (sf:GetVerticalScroll() or 0) - delta * 40)))
        end)
    end
    changelogPopup:Show()
end
Config.ShowChangelog = ShowChangelogPopup

local function BuildAbout(parent, width)
    local card = UI.Card(parent, width, nil)
    local f = card.frame
    card:Gap(6)

    local logo = f:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(UI.MEDIA .. "JulsanityUI.tga")
    logo:SetSize(56, 56)
    logo:SetPoint("TOPLEFT", 20, -22)
    local title = UI.Text(f, "", "text", 20)
    title:SetText(("|cff%sJulsanityUI|r DataBars"):format(UI.AccentHex()))
    UI.OnAccent(title, function(s) s:SetText(("|cff%sJulsanityUI|r DataBars"):format(UI.AccentHex())) end)
    title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 14, -6)
    local sub = UI.Text(f, ("%s %s  \194\183  %s"):format(L["Version"], ns.VERSION or "?", L["by Julsanity"]), "textDim", 12)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    card.y = 22 + 56 + 18

    card:Hint(L["JulsanityUI DataBars is an independent, third-party plugin for EllesmereUI."], "text", 13)
    card:Hint(L["It is not part of EllesmereUI and is not created, maintained, or endorsed by the EllesmereUI team."], "textDim", 12)
    card:Hint(L["Please do not request support for this addon in the EllesmereUI Discord."], "danger", 12)
    card:Hint(L["For bugs or feature requests, use this addon's own GitHub or CurseForge page."], "textDim", 12)
    card:Gap(4)

    local holder = CreateFrame("Frame", nil, f)
    holder:SetSize(card.inner, 30)
    local defs = {
        { "CurseForge", UI.MEDIA .. "Icons\\Links\\curseforge.tga", function() ShowLinkPopup(CURSEFORGE_URL) end },
        { "GitHub",     UI.MEDIA .. "Icons\\Links\\github.tga",     function() ShowLinkPopup(GITHUB_URL) end },
        { L["Changelog"], UI.MEDIA .. "Icons\\info.tga",            ShowChangelogPopup },
    }
    holder.buttons = {}
    for i, d in ipairs(defs) do
        local b = UI.Button(holder, d[1], 150, 30)
        b:SetIcon(d[2], 16)
        b:SetPoint("LEFT", (i - 1) * 160, 0)
        b:SetOnClick(d[3])
        holder.buttons[i] = b
    end
    card:Place(holder, 30)
    card:Finish()
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    return f:GetHeight()
end

--------------------------------------------------------------------------------
--  Dispatch
--------------------------------------------------------------------------------
local BUILDERS = {
    General    = BuildGeneral,
    Layout     = BuildLayout,
    Appearance = BuildAppearance,
    DataTexts  = BuildDataTexts,
    Profiles   = BuildProfiles,
    About      = BuildAbout,
}

--- Build `pageName` into `parent` (`width` wide). Returns the content height.
function Config.BuildPage(pageName, parent, width)
    Config:ClampSelection()
    local fn = BUILDERS[pageName] or BuildGeneral
    return fn(parent, width or 920) + 8
end

--- Pages that edit the bar picked in the footer.
Config.PER_BAR = { Layout = true, Appearance = true, DataTexts = true }
