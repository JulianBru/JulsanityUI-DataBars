--------------------------------------------------------------------------------
--  Modules/Renderer.lua  -  Applies appearance + text styling to a bar/slots
--
--  Pure presentation. Reads a bar's `appearance` block and pushes it onto the
--  structural frame/textures created by Bar.lua. Borders use EllesmereUI's
--  pixel-perfect multiplier (PP.mult) so 1px stays 1px at any UI scale. Every
--  function takes the bar instance it operates on.
--------------------------------------------------------------------------------
local _, ns = ...
local Renderer = ns.Renderer
local max = math.max

local function PixelMult()
    local PP = EllesmereUI and (EllesmereUI.PanelPP or EllesmereUI.PP)
    return (PP and PP.mult) or 1
end

local function unpackColor(c, dr, dg, db, da)
    if type(c) == "table" then
        return c[1] or dr, c[2] or dg, c[3] or db, c[4] or da or 1
    end
    return dr, dg, db, da or 1
end

--------------------------------------------------------------------------------
--  Rounded corners
--
--  Rounded bars draw their background, border and shadow from nine-sliced white
--  textures in Media/Corners: fill-R (a filled rounded rectangle of radius R)
--  and ring-R-T (its outline, T pixels thick). The square path below is the
--  untouched 1.x renderer.
--------------------------------------------------------------------------------
local CORNER_DIR = "Interface\\AddOns\\" .. ns.FOLDER .. "\\Media\\Corners\\"
local PRESET_RADIUS = { SQUARE = 0, R3 = 3, R5 = 5, R8 = 8 }
Renderer.MAX_RADIUS = 16

--- The corner radius a bar's appearance asks for (0 = square).
function Renderer.CornerRadius(A)
    local style = A and A.cornerStyle or "SQUARE"
    if style == "CUSTOM" then
        local r = math.floor(tonumber(A.cornerRadius) or 6)
        return math.max(1, math.min(Renderer.MAX_RADIUS, r))
    end
    return PRESET_RADIUS[style] or 0
end

local function SliceTex(tex, file, margin)
    tex:SetTexture(CORNER_DIR .. file .. ".tga")
    if tex.SetTextureSliceMargins and Enum and Enum.UITextureSliceMode then
        tex:SetTextureSliceMargins(margin, margin, margin, margin)
        tex:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
    end
end

local function RoundTextures(f)
    if not f.round then
        f.round = {
            shadow = f:CreateTexture(nil, "BACKGROUND", nil, -2),
            fill   = f:CreateTexture(nil, "BACKGROUND", nil, -1),
            ring   = f:CreateTexture(nil, "BORDER"),
        }
    end
    return f.round
end

local function HideRound(f)
    if f.round then
        for _, t in pairs(f.round) do t:Hide() end
    end
end

-- Draw the rounded variant. Returns false when the bar is too small for any
-- rounding (the caller then falls back to square).
local function ApplyRounded(f, A, radius)
    local w, h = f:GetWidth() or 0, f:GetHeight() or 0
    radius = math.min(radius, math.floor(math.min(w, h) / 2))
    if radius < 1 then return false end
    local R = RoundTextures(f)

    local br, bgc, bb, ba = unpackColor(A.bgColor, 0.03, 0.045, 0.05, 0.9)
    SliceTex(R.fill, "fill-" .. radius, radius + 1)
    R.fill:ClearAllPoints(); R.fill:SetAllPoints(f)
    R.fill:SetVertexColor(br, bgc, bb, ba)
    R.fill:Show()

    if A.border then
        local t = math.max(1, math.min(6, math.floor(A.borderSize or 1)))
        SliceTex(R.ring, ("ring-%d-%d"):format(radius, t), math.max(radius, t) + 1)
        R.ring:ClearAllPoints(); R.ring:SetAllPoints(f)
        R.ring:SetVertexColor(unpackColor(A.borderColor, 0, 0, 0, 1))
        R.ring:Show()
    else
        R.ring:Hide()
    end

    if A.shadow then
        local sr = radius + 1
        SliceTex(R.shadow, ("ring-%d-1"):format(sr), sr + 1)
        R.shadow:ClearAllPoints()
        R.shadow:SetPoint("TOPLEFT", f, "TOPLEFT", -1, 1)
        R.shadow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 1, -1)
        R.shadow:SetVertexColor(0, 0, 0, 0.5)
        R.shadow:Show()
    else
        R.shadow:Hide()
    end
    return true
end

--------------------------------------------------------------------------------
--  Background / border / shadow
--------------------------------------------------------------------------------
function Renderer:ApplyAppearance(bar)
    local f = bar and bar.frame
    if not f then return end
    local A = ns.BarCfg(bar.index).appearance
    local mult = PixelMult()

    local radius = Renderer.CornerRadius(A)
    if radius > 0 and ApplyRounded(f, A, radius) then
        f.bg:Hide()
        for _, tex in pairs(f.border) do tex:Hide() end
        for _, tex in pairs(f.shadow) do tex:Hide() end
        f:SetAlpha(A.alpha or 1)
        return
    end
    HideRound(f)
    f.bg:Show()

    -- Background: a LibSharedMedia statusbar texture tinted by bgColor, or a
    -- solid colour when no texture is selected.
    local br, bgc, bb, ba = unpackColor(A.bgColor, 0.03, 0.045, 0.05, 0.9)
    local texPath = ns.EUI:ResolveStatusbar(A.bgTexture)
    if texPath then
        f.bg:SetTexture(texPath)
        f.bg:SetVertexColor(br, bgc, bb, ba)
    else
        f.bg:SetColorTexture(br, bgc, bb, ba)
    end
    f:SetAlpha(A.alpha or 1)

    local b = f.border
    if A.border then
        local size = max(A.borderSize or 1, 1) * mult
        local br, bg, bb, ba = unpackColor(A.borderColor, 0, 0, 0, 1)
        for _, tex in pairs(b) do tex:SetColorTexture(br, bg, bb, ba); tex:Show() end

        b.top:ClearAllPoints()
        b.top:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        b.top:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
        b.top:SetHeight(size)

        b.bottom:ClearAllPoints()
        b.bottom:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
        b.bottom:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
        b.bottom:SetHeight(size)

        b.left:ClearAllPoints()
        b.left:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        b.left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
        b.left:SetWidth(size)

        b.right:ClearAllPoints()
        b.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
        b.right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
        b.right:SetWidth(size)
    else
        for _, tex in pairs(b) do tex:Hide() end
    end

    local s = f.shadow
    if A.shadow then
        local sw = 1 * mult
        for _, tex in pairs(s) do tex:SetColorTexture(0, 0, 0, 0.5); tex:Show() end

        s.top:ClearAllPoints()
        s.top:SetPoint("BOTTOMLEFT", f, "TOPLEFT", -sw, 0)
        s.top:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", sw, 0)
        s.top:SetHeight(sw)

        s.bottom:ClearAllPoints()
        s.bottom:SetPoint("TOPLEFT", f, "BOTTOMLEFT", -sw, 0)
        s.bottom:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", sw, 0)
        s.bottom:SetHeight(sw)

        s.left:ClearAllPoints()
        s.left:SetPoint("TOPRIGHT", f, "TOPLEFT", 0, 0)
        s.left:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", 0, 0)
        s.left:SetWidth(sw)

        s.right:ClearAllPoints()
        s.right:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, 0)
        s.right:SetPoint("BOTTOMLEFT", f, "BOTTOMRIGHT", 0, 0)
        s.right:SetWidth(sw)
    else
        for _, tex in pairs(s) do tex:Hide() end
    end
end

--------------------------------------------------------------------------------
--  Text styling
--------------------------------------------------------------------------------
function Renderer:ApplyText(bar, slot)
    if not slot or not slot.text then return end
    local A = ns.BarCfg(bar.index).appearance
    local fontPath = ns.EUI:ResolveFont(A.font)
    local outline  = (A.fontOutline and A.fontOutline ~= "NONE") and A.fontOutline or ""
    slot.text:SetFont(fontPath, A.fontSize or 12, outline)

    local r, g, b, a
    if A.useCustomTextColor and type(A.textColor) == "table" then
        r, g, b, a = unpackColor(A.textColor, 1, 1, 1, 0.9)
    else
        r, g, b, a = 1, 1, 1, 0.9
    end
    slot.text:SetTextColor(r, g, b, a)
    slot._baseColor = { r, g, b, a }
end

function Renderer:UpdateFonts(bar)
    local c = ns.BarCfg(bar.index)
    local n = c.behavior.numSlots or 1
    for i = 1, n do
        local slot = ns.Slot.Get(bar, i)
        if slot then self:ApplyText(bar, slot) end
    end
    ns.Bar.Layout(bar)
end

function Renderer:UpdateAll(bar)
    self:ApplyAppearance(bar)
    self:UpdateFonts(bar)
end
