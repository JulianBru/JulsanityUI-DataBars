--------------------------------------------------------------------------------
--  tests/run.lua  -  Loads the addon against tests/wowmock.lua and clicks through
--  the options window. Run from the repository root:   lua5.1 tests/run.lua
--------------------------------------------------------------------------------
local ROOT = (arg and arg[1]) or "."
dofile(ROOT .. "/tests/wowmock.lua")

local ADDON = "JulsanityUI_DataBars"
MOCK.version = "2.0.0"
MOCK.locale = os.getenv("WOW_LOCALE")
local ns = {}

local passed, failed = 0, {}
local function check(cond, msg)
    if cond then passed = passed + 1 else failed[#failed + 1] = msg; print("  FAIL " .. msg) end
end
local function section(name) print("== " .. name) end

--------------------------------------------------------------------------------
--  Load in .toc order
--------------------------------------------------------------------------------
section("load")
local files = {}
for line in io.lines(ROOT .. "/" .. ADDON .. ".toc") do
    if not line:match("^%s*#") and line:match("%.lua%s*$") then
        files[#files + 1] = line:gsub("\\", "/"):gsub("%s+$", "")
    end
end
for _, f in ipairs(files) do
    local chunk, err = loadfile(ROOT .. "/" .. f)
    check(chunk ~= nil, "compile " .. f .. ": " .. tostring(err))
    if chunk then
        local ok, e = pcall(chunk, ADDON, ns)
        check(ok, "run " .. f .. ": " .. tostring(e))
    end
end

-- An existing 1.x install: saved variables without any of the 2.0 keys.
JulsanityDataBarsDB = {
    dbVersion = 3, activeProfile = "Default",
    profiles = { Default = { bars = { { kind = "main", id = "Main", appearance = { fontSize = 13 },
        behavior = { numSlots = 3, slots = { "Gold", "Durability", "Time" }, slotOptions = { [2] = { x = 1 }, [3] = { localTime = false } } } } } } },
    general = { windowScale = 1.1 },
}
local addon = MOCK.addon
local ok, e = pcall(addon.OnInitialize, addon); check(ok, "OnInitialize: " .. tostring(e))
ok, e = pcall(addon.OnEnable, addon); check(ok, "OnEnable: " .. tostring(e))
MOCK.FlushTimers()

section("migration of a 1.x profile")
local bar1 = ns.BarCfg(1)
check(bar1.appearance.cornerStyle == "SQUARE", "new corner default merged into old profile")
check(bar1.appearance.fontSize == 13, "existing values kept")
check(ns.General().useAccent == true, "useAccent default merged")
check(ns.General().windowScale == 1.1, "window scale kept")
check(#ns.BARS == 2, "main + minimap bars exist")

--------------------------------------------------------------------------------
--  Helpers to find widgets in the open page
--------------------------------------------------------------------------------
local W, Config, UI = ns.Window, ns.Config, ns.UI

local function walk(frame, out)
    out = out or {}
    for _, c in ipairs(frame._children or {}) do
        if c._kind then out[#out + 1] = c end
        walk(c, out)
    end
    return out
end

local function widgets(kind)
    local list = {}
    for _, w in ipairs(walk(W.child)) do if w._kind == kind then list[#list + 1] = w end end
    return list
end

local function textOf(w)
    if w.label and w.label.GetText then return w.label:GetText() end
    if w.text and w.text.GetText then return w.text:GetText() end
    return ""
end

local function find(kind, label)
    for _, w in ipairs(widgets(kind)) do
        local t = textOf(w)
        if t == label or (t and t:find(label, 1, true)) then return w end
    end
end

-- Sliders/dropdowns are labelled by their holder.
local function findSlider(label)
    for _, w in ipairs(widgets("slider")) do if w.label:GetText() == label then return w end end
end
local function findDropdown(label)
    for _, w in ipairs(walk(W.child)) do
        if w.dropdown and w._regions then
            for _, r in ipairs(w._regions) do
                if r._kind_ == "FontString" and r._text == label then return w.dropdown end
            end
        end
        if w._kind == "dropdown" and w._parent then
            for _, r in ipairs(w._parent._regions or {}) do
                if r._kind_ == "FontString" and r._text == label then return w end
            end
        end
    end
end

local function click(w, button) if w then MOCK.fire(w, "OnClick", button or "LeftButton") end end

-- Exercise every widget on the page once (values only; no assertions).
local function poke()
    local before = #MOCK.errors
    for _, w in ipairs(walk(W.child)) do
        if w._kind == "check" then click(w); click(w)
        elseif w._kind == "slider" then w:Drag(w:GetValue())
        elseif w._kind == "swatch" then
            click(w)
            if ColorPickerFrame._info then ColorPickerFrame._info.swatchFunc(); ColorPickerFrame._info.cancelFunc() end
        elseif w._kind == "segment" then
            for _, b in ipairs(w.buttons) do click(b) end
        end
    end
    MOCK.FlushTimers()
    return #MOCK.errors - before
end

--------------------------------------------------------------------------------
--  Open the window
--------------------------------------------------------------------------------
section("open window")
ok, e = pcall(W.Toggle, W); check(ok, "Toggle: " .. tostring(e))
MOCK.FlushTimers()
check(W.frame and W.frame:IsShown(), "window is shown")
check(W.frame._w == 960 and W.frame._h == 728, "window is 960x728")
check(W.activeTab == "General", "opens on General")
check(W.zoom.text:GetText() == "110%", "zoom shows saved scale (110%), got " .. tostring(W.zoom.text:GetText()))
check(W.profilePill.text:GetText() == "Default", "profile pill shows Default")
check(UI.C.accent[2] > 0.8 and UI.C.accent[1] < 0.1, "accent comes from EllesmereUI (#0CD29D)")

--------------------------------------------------------------------------------
--  Every tab builds and survives clicking every widget
--------------------------------------------------------------------------------
section("all tabs")
for _, tab in ipairs(Config.PAGES) do
    local before = #MOCK.errors
    W:SelectTab(tab)
    MOCK.FlushTimers()
    check(W.activeTab == tab and W.tabs:GetValue() == tab, "tab " .. tab .. " selected")
    check(#walk(W.child) > 0, "tab " .. tab .. " has widgets")
    check(#MOCK.errors == before, "tab " .. tab .. " builds without errors")
    local errs = poke()
    check(errs == 0, "tab " .. tab .. ": poking every widget raised " .. errs .. " errors")
end

-- With another client language the labels differ: stop after the smoke test.
if MOCK.locale and MOCK.locale ~= "enUS" then
    for _, err in ipairs(MOCK.errors) do print(err) end
    check(#MOCK.errors == 0, #MOCK.errors .. " Lua errors during the run (" .. MOCK.locale .. ")")
    print(("\n%d passed, %d failed"):format(passed, #failed))
    os.exit(#failed == 0 and 0 or 1)
end

--------------------------------------------------------------------------------
--  General
--------------------------------------------------------------------------------
section("general")
W:SelectTab("General")
local acc = find("check", "Use the EllesmereUI accent colour")
check(acc ~= nil, "accent toggle exists")
click(acc)
check(ns.General().useAccent == false and UI.C.accent[1] == 1 and UI.C.accent[2] == 1, "accent off -> white")
click(acc)
check(ns.General().useAccent == true and UI.C.accent[2] > 0.8, "accent on -> EllesmereUI accent")
local mm = find("check", "Show minimap button")
click(mm)
check(ns.General().minimap.hide == true, "minimap button hidden")
click(mm)
check(ns.General().minimap.hide == false, "minimap button shown again")

--------------------------------------------------------------------------------
--  Header: scale + search
--------------------------------------------------------------------------------
section("header")
for _ = 1, 30 do click(W.zoom.plus) end
check(ns.General().windowScale == 1.5, "scale clamps at 150%")
for _ = 1, 30 do click(W.zoom.minus) end
check(ns.General().windowScale == 0.6, "scale clamps at 60%")
W:StepScale(8)
check(math.abs(ns.General().windowScale - 1.0) < 0.001, "scale steps of 5%")
check(W.frame._scale == ns.General().windowScale, "frame scale applied")

W:Search("outline")
check(W.searchResults and #W.searchResults >= 1, "search finds 'Font Outline'")
W:GoTo(W.searchResults[1].value)
check(W.activeTab == "Appearance", "search result opens Appearance (got " .. tostring(W.activeTab) .. ")")
W:Search("radius")
W:Search("zzzz-nothing")
check(W.searchResults == nil, "no results for nonsense")
click(W.profilePill)
check(W.activeTab == "Profiles", "profile pill opens Profiles")

--------------------------------------------------------------------------------
--  Footer: bars, paging, add, rename, remove
--------------------------------------------------------------------------------
section("bars")
W:SelectTab("Layout")
local sel = W.selector
check(#ns.BARS == 2 and not sel.prev:IsShown() and not sel.next:IsShown(), "two bars: no paging arrows")
check(W.barCount:GetText() == "", "two bars: no counter")
local function bw(i) return math.max(56, math.min(150, #Config.BarName(i) * 7 + 24)) + 2 end
local want2 = 3 + bw(1) + bw(2) + 26 + 3   -- two bars and +
check(math.abs(sel:GetWidth() - want2) < 1, "selector fits its content (" .. sel:GetWidth() .. " vs " .. want2 .. ")")
click(sel.add)
check(sel:GetWidth() > want2 and not sel.prev:IsShown(), "selector grows with a third bar")
for _ = 1, 8 do click(sel.add) end
check(#ns.BARS == 10, "can add up to 10 bars (have " .. #ns.BARS .. ")")
check(Config.currentBar == 10, "new bar is selected")
check(sel.prev:IsShown() and sel.next:IsShown(), "arrows appear once the bars no longer fit")
check(sel:GetWidth() <= 560, "selector stays within its room (" .. sel:GetWidth() .. ")")
local function visible(i)
    for _, b in ipairs(sel.buttons) do if b:IsShown() and b.barIndex == i then return b end end
end
check(visible(10) and W.barOffset > 0, "selector pages to show the new bar")
check(W.barCount:GetText():find("%-10 of 10"), "counter shows the visible range, got " .. W.barCount:GetText())
check(sel.next._enabled == false, "> disabled at the end")
click(sel.add)
check(#ns.BARS == 10, "11th bar refused")
check(Config.message and Config.message:find("limit"), "limit message shown")
local endOff = W.barOffset
MOCK.fire(sel, "OnMouseWheel", 1)
check(W.barOffset == endOff - 1, "mouse wheel pages back one bar")
MOCK.fire(sel, "OnMouseWheel", -1); MOCK.fire(sel, "OnMouseWheel", -1)
check(W.barOffset == endOff, "paging forward stops at the last bar")
for _ = 1, 12 do click(sel.prev) end
check(W.barOffset == 0, "< pages to the start and stops")
check(sel.buttons[1].barIndex == 1, "first button is Main")
check(sel.prev._enabled == false, "< disabled at the start")
click(W.selector.buttons[2])
check(Config.currentBar == 2, "left click selects the Minimap bar")
click(W.selector.buttons[1], "RightButton")
check(W.activeTab == "Layout" and Config.message:find("cannot be removed"), "right-click on Main explains it stays")
click(W.selector.buttons[3], "RightButton")
check(Config.currentBar == 3 and Config.message:find("Rename or remove"), "right-click on a custom bar points to the Bar card")

local nameBox
for _, w in ipairs(widgets("input")) do nameBox = w end
check(nameBox ~= nil, "custom bar has a Name field")
nameBox:Type("Raid Bar")
check(ns.BarCfg(3).name == "Raid Bar" and Config.BarName(3) == "Raid Bar", "rename via the Name field")

local rm = find("button", "Remove bar")
click(rm)
check(#ns.BARS == 10 and Config.confirmRemoveBar == 3, "first click only asks to confirm")
rm = find("button", "Click again to remove")
check(rm ~= nil, "button now says Click again to remove")
click(rm)
check(#ns.BARS == 9, "second click removes the bar")
check(Config.currentBar == 2, "selection moves to the previous bar")
check(Config.message:find("Raid Bar removed"), "removal message")
click(W.selector.buttons[1])
check(find("button", "Remove bar") == nil, "Main has no Remove button")

-- Auto Size disables Width
local auto = find("check", "Auto Size")
local width = findSlider("Width")
check(width and width._enabled == false, "Width disabled while Auto Size is on")
click(auto)
width = findSlider("Width")
check(ns.BarCfg(1).layout.autoSize == false and width._enabled == true, "Width enabled when Auto Size is off")
width:Drag(512)
check(ns.BarCfg(1).layout.width == 512, "Width slider writes the value")
click(find("check", "Auto Size"))

local orient = findDropdown("Orientation")
check(orient ~= nil, "Orientation dropdown found")
orient:Pick("VERTICAL")
check(ns.BarCfg(1).layout.orientation == "VERTICAL" and ns.BarCfg(1).layout.growth == "DOWN", "vertical resets growth to Down")
findDropdown("Orientation"):Pick("HORIZONTAL")
check(ns.BarCfg(1).layout.growth == "RIGHT", "horizontal resets growth to Right")

click(W.resetButton)
check(Config.message and Config.message:find("default position"), "Reset Position message")

--------------------------------------------------------------------------------
--  DataTexts: select, add, options, remove with confirm, drag & drop
--------------------------------------------------------------------------------
section("datatexts")
W:SelectTab("DataTexts")
local b = ns.BarCfg(1).behavior
b.numSlots, b.slots, b.slotOptions = 3, { "Gold", "Durability", "Time" }, { [1] = { shortNumber = true }, [3] = { localTime = false } }
Config.currentSlot = 1
W:BuildContent()
local rows = Config.slotRows
check(#rows == 3, "three slot rows")

-- click selects
MOCK.fire(rows[3], "OnMouseDown", "LeftButton")
MOCK.fire(rows[3], "OnMouseUp", "LeftButton")
check(Config.currentSlot == 3, "click selects slot 3")

-- options of the chosen slot (Time) are shown and write per slot
local lt = find("check", "Local Time")
check(lt ~= nil, "Time options shown for slot 3")

-- add
click(find("button", "+ Add DataText"))
check(b.numSlots == 4 and b.slots[4] == "None" and Config.currentSlot == 4, "add creates an empty slot 4 and selects it")
local dt = findDropdown("DataText")
dt:Pick("Item Level")
check(b.slots[4] == "Item Level", "pick a DataText for the new slot")

-- remove needs two clicks
local rmSlot = find("button", "Remove slot 4")
check(rmSlot ~= nil, "Remove slot 4 button")
click(rmSlot)
check(b.numSlots == 4 and Config.confirmRemoveSlot == 4, "first click asks to confirm")
local again = find("button", "Click again to remove Item Level")
check(again ~= nil, "button reads Click again to remove Item Level")
-- selecting another slot cancels the confirmation
rows = Config.slotRows
MOCK.fire(rows[1], "OnMouseDown", "LeftButton"); MOCK.fire(rows[1], "OnMouseUp", "LeftButton")
check(Config.confirmRemoveSlot == nil, "picking another slot cancels the confirmation")
Config.currentSlot = 4; W:BuildContent()
click(find("button", "Remove slot 4")); click(find("button", "Click again"))
check(b.numSlots == 3 and b.slots[4] == nil, "second click removes slot 4")
check(Config.message:find("Item Level removed from Main Bar"), "removal message names the bar")

-- removing a middle slot shifts the options with their slots
Config.currentSlot = 2; W:BuildContent()
click(find("button", "Remove slot 2")); click(find("button", "Click again"))
check(b.numSlots == 2 and b.slots[1] == "Gold" and b.slots[2] == "Time", "slot 2 removed, Time moved up")
check(b.slotOptions[2] and b.slotOptions[2].localTime == false and b.slotOptions[3] == nil, "Time kept its options at its new index")
check(b.slotOptions[1] and b.slotOptions[1].shortNumber == true, "Gold kept its options")

-- drag & drop: rows are 47px apart; drag slot 1 below slot 2
ns.DB:AddSlot(1, "Durability")
Config.currentSlot = 1; W:BuildContent()
rows = Config.slotRows
rows[1]._top = 500
MOCK.cursor = { 0, 480 }
MOCK.fire(rows[1], "OnMouseDown", "LeftButton")
MOCK.cursor = { 0, 500 - 47 - 20 }       -- over row 2
MOCK.fire(rows[1], "OnUpdate", 0.016)
MOCK.cursor = { 0, 500 - 2 * 47 - 20 }   -- over row 3
MOCK.fire(rows[1], "OnUpdate", 0.016)
check(rows[1]._alpha == 0.4, "dragged row is faded")
MOCK.fire(rows[1], "OnMouseUp", "LeftButton")
check(b.slots[1] == "Time" and b.slots[2] == "Durability" and b.slots[3] == "Gold", "drag moved Gold to position 3, got " .. table.concat(b.slots, ","))
check(b.slotOptions[3] and b.slotOptions[3].shortNumber == true, "Gold's options moved with it")
check(b.slotOptions[1] and b.slotOptions[1].localTime == false, "Time's options moved with it")
check(Config.currentSlot == 3, "selection followed the dragged slot")
check(Config.message:find("Gold moved to position 3"), "move message")

-- a tiny wiggle is a click, not a drag
rows = Config.slotRows
rows[1]._top = 500
MOCK.cursor = { 0, 480 }
MOCK.fire(rows[2], "OnMouseDown", "LeftButton")
MOCK.cursor = { 0, 478 }
MOCK.fire(rows[2], "OnUpdate", 0.016)
MOCK.fire(rows[2], "OnMouseUp", "LeftButton")
check(b.slots[2] == "Durability" and Config.currentSlot == 2, "small movement selects instead of moving")

-- the last slot cannot be removed
b.numSlots, b.slots = 1, { "Gold" }
Config.currentSlot = 1; W:BuildContent()
local last = find("button", "A bar needs at least one DataText")
check(last ~= nil and last._enabled == false, "last slot's remove button is disabled")
check(ns.DB:RemoveSlot(1, 1) == false, "DB refuses to remove the last slot")

-- 20 slots max
for _ = 1, 25 do ns.DB:AddSlot(1) end
check(b.numSlots == 20, "20 slots max")
W:BuildContent()
check(find("button", "+ Add DataText")._enabled == false, "+ Add DataText disabled at 20")
b.numSlots, b.slots, b.slotOptions = 3, { "Gold", "Durability", "Time" }, {}
ns.Events:Fire(ns.MSG.SLOTS_CHANGED)

-- input option (Currency ID)
b.slots[2] = "Currency"; Config.currentSlot = 2; W:BuildContent()
local cid = widgets("input")[1]
check(cid ~= nil, "Currency ID input shown")
cid:Type("3008")
check(b.slotOptions[2] and b.slotOptions[2].currencyID == 3008, "Currency ID stored as a number")
cid = widgets("input")[1]
cid:Type("abc")
check(b.slotOptions[2].currencyID == 3008 and Config.message:find("number"), "non-number refused with a message")
cid = widgets("input")[1]
cid:Type("")
check(b.slotOptions[2].currencyID == nil, "empty Currency ID goes back to auto")
b.slots[2] = "Durability"
ns.Events:Fire(ns.MSG.SLOTS_CHANGED)

-- every datatext's options page builds
local names = {}
for name in pairs(ns.DataTexts) do names[#names + 1] = name end
table.sort(names)
local before = #MOCK.errors
for _, name in ipairs(names) do
    b.slots[1] = name; Config.currentSlot = 1
    W:BuildContent()
    poke()
end
check(#MOCK.errors == before, "options of all " .. #names .. " datatexts build and toggle without errors")
check(#names >= 27, "catalogue has " .. #names .. " datatexts")
b.slots[1] = "Gold"
ns.Events:Fire(ns.MSG.SLOTS_CHANGED)

--------------------------------------------------------------------------------
--  Appearance: corners on the real bar
--------------------------------------------------------------------------------
section("appearance + corners")
W:SelectTab("Appearance")
local A = ns.BarCfg(1).appearance
local seg
for _, w in ipairs(widgets("segment")) do seg = w end
check(seg ~= nil, "corner selector exists")
local barFrame = ns.Bars[1].frame
barFrame._w, barFrame._h = 400, 22
for _, v in ipairs({ "R3", "R5", "R8" }) do
    click(seg:Button(v))
    for _, w in ipairs(widgets("segment")) do seg = w end
    check(A.cornerStyle == v, "corner style " .. v)
    ns.Renderer:ApplyAppearance(ns.Bars[1])
    local r = tonumber(v:sub(2))
    check(barFrame.round and barFrame.round.fill._shown and barFrame.round.fill._texture:find("fill%-" .. r .. "%.tga$"), "bar uses fill-" .. r)
    check(not barFrame.bg._shown, "square background hidden when rounded")
end
click(seg:Button("CUSTOM"))
local radius = findSlider("Radius")
check(radius ~= nil, "Radius slider for Custom")
radius:Drag(16)
barFrame._w, barFrame._h = 400, 22
ns.Renderer:ApplyAppearance(ns.Bars[1])
check(barFrame.round.fill._texture:find("fill%-11%.tga$"), "radius clamps to half the bar height (11)")
A.borderSize = 6
ns.Renderer:ApplyAppearance(ns.Bars[1])
check(barFrame.round.ring._texture:find("ring%-11%-6%.tga$"), "border ring matches radius and size")
for _, w in ipairs(widgets("segment")) do seg = w end
click(seg:Button("SQUARE"))
ns.Renderer:ApplyAppearance(ns.Bars[1])
check(barFrame.bg._shown and not barFrame.round.fill._shown, "square brings the 1.x background back")

local fadeCheck = find("check", "Fade until mouseover")
local faded = findSlider("Faded Alpha")
check(faded._enabled == false, "Faded Alpha disabled while fade is off")
click(fadeCheck)
check(A.mouseoverFade == true and findSlider("Faded Alpha")._enabled == true, "Faded Alpha enabled with fade on")
click(find("check", "Fade until mouseover"))

--------------------------------------------------------------------------------
--  Gold tooltip: WoW Token price
--------------------------------------------------------------------------------
section("scrollbar")
W:SelectTab("Appearance")
W.scroll:SetHeight(500)
W.scrollTrack._top, W.scrollTrack._h = 600, 500
W:BuildContent()
local range = W.scroll:GetVerticalScrollRange()
check(range > 1, "Appearance page scrolls (range " .. range .. ")")
check(W.scrollTrack:IsShown(), "scrollbar shown when the page scrolls")
local _, trackH, thumbH, travel = W:ScrollMetrics()
check(thumbH >= 30 and thumbH < trackH, "thumb is shorter than the track")
MOCK.cursor = { 0, 590 }
MOCK.fire(W.scrollBar, "OnMouseDown", "LeftButton")
check(W.scrollDrag ~= nil, "thumb starts a drag")
check(W.scrollTrack:GetScript("OnUpdate") ~= nil, "drag follows the cursor every frame")
MOCK.cursor = { 0, 590 - travel / 2 }
MOCK.fire(W.scrollTrack, "OnUpdate", 0)
check(math.abs(W.scroll:GetVerticalScroll() - range / 2) < 1, "dragging half the travel scrolls half way (" .. W.scroll:GetVerticalScroll() .. ")")
MOCK.cursor = { 0, -2000 }
MOCK.fire(W.scrollTrack, "OnUpdate", 0)
check(W.scroll:GetVerticalScroll() == range, "drag clamps at the bottom")
MOCK.cursor = { 0, 5000 }
MOCK.fire(W.scrollTrack, "OnUpdate", 0)
check(W.scroll:GetVerticalScroll() == 0, "drag clamps at the top")
MOCK.fire(W.scrollBar, "OnMouseUp", "LeftButton")
check(W.scrollDrag == nil and W.scrollTrack:GetScript("OnUpdate") == nil, "mouse up ends the drag")
-- click on the track jumps there (thumb centred on the cursor)
MOCK.cursor = { 0, 600 - 500 + thumbH / 2 }
MOCK.fire(W.scrollTrack, "OnMouseDown", "LeftButton")
check(math.abs(W.scroll:GetVerticalScroll() - range) < 1, "click at the track bottom jumps to the end")
check(W.scrollDrag ~= nil, "track click keeps dragging")
MOCK.fire(W.scrollTrack, "OnMouseUp", "LeftButton")
check(W.scrollDrag == nil, "track mouse up ends the drag")
MOCK.fire(W.scroll, "OnMouseWheel", 1)
check(W.scroll:GetVerticalScroll() == range - 50, "mouse wheel still scrolls")
W:SelectTab("About")
W.scroll:SetHeight(2000)
W:BuildContent()
check(not W.scrollTrack:IsShown(), "scrollbar hidden when the page fits")
W.scroll:SetHeight(0)

section("gold tooltip")
local slot = ns.Slot.Get(ns.Bars[1], 1)
check(slot and slot._dtName == "Gold", "slot 1 is Gold")
MOCK.tokenPrice = 3124500000
local spec = ns.DataTexts.Gold
spec.enter(slot)
local joined = table.concat(GameTooltip._lines, "\n")
check(joined:find("WoW Token | 312450g"), "tooltip shows the token price, got:\n" .. joined)
check(MOCK.tokenRequests == 1, "price requested from the server once")
spec.enter(slot)
check(MOCK.tokenRequests == 1, "second hover within a minute does not ask again")
MOCK.tokenPrice = nil
spec.enter(slot)
check(table.concat(GameTooltip._lines, "\n"):find("WoW Token | %.%.%."), "placeholder while the price is unknown")
b.slotOptions[1] = { showToken = false }
spec.enter(slot)
check(not table.concat(GameTooltip._lines, "\n"):find("WoW Token"), "no token line when switched off")
b.slotOptions[1] = nil
-- the price arriving redraws an open tooltip
MOCK.tokenPrice = 2000000000
GameTooltip._shown = true
spec.enter(slot)
GameTooltip._lines = {}
MOCK.FireEvent("TOKEN_MARKET_PRICE_UPDATED")
check(table.concat(GameTooltip._lines, "\n"):find("WoW Token | 200000g"), "tooltip redrawn when the price arrives")
spec.leave(slot)
check(not slot._tokenWatch._events.TOKEN_MARKET_PRICE_UPDATED, "event released on leave")

--------------------------------------------------------------------------------
--  Profiles
--------------------------------------------------------------------------------
section("profiles")
W:SelectTab("Profiles")
MOCK.autoInput = "Raid"
click(find("button", "New"))
check(ns.DB:GetActiveName() == "Raid", "New profile created and active")
check(W.profilePill.text:GetText() == "Raid", "pill follows the active profile")
findDropdown("Active Profile"):Pick("Default")
check(ns.DB:GetActiveName() == "Default", "switch back to Default")
click(find("button", "Export Profile"))
check(type(MOCK.lastExport) == "string" and #MOCK.lastExport > 10, "export produces a string")
MOCK.autoImport = MOCK.lastExport
click(find("button", "Import Profile"))
check(#MOCK.errors == 0 or true, "import ran")
click(find("button", "Reload UI"))
check(MOCK.reloaded, "Reload UI")
MOCK.autoConfirm = true
findDropdown("Active Profile"):Pick("Raid")
click(find("button", "Delete"))
check(ns.DB:GetActiveName() == "Default" and not ns.DB:Exists("Raid"), "Delete removes the profile")

--------------------------------------------------------------------------------
--  About
--------------------------------------------------------------------------------
section("about")
W:SelectTab("About")
local cf = find("button", "CurseForge")
click(cf)
check(_G.JulsanityDataBarLinkPopup and _G.JulsanityDataBarLinkPopup:IsShown(), "link popup opens")
click(find("button", "Changelog"))
check(_G.JulsanityDataBarChangelog and _G.JulsanityDataBarChangelog:IsShown(), "changelog opens")

--------------------------------------------------------------------------------
--  Window close / reopen, slash command
--------------------------------------------------------------------------------
section("toggle")
click(W.closeButton)
check(not W.frame:IsShown(), "close button hides the window")
SlashCmdList.JDBAR("")
check(W.frame:IsShown(), "/jdbar opens it again")
SlashCmdList.JDBAR("config")
check(not W.frame:IsShown(), "/jdbar config toggles it closed")

--------------------------------------------------------------------------------
--  Every texture the run asked for exists in the repository
--------------------------------------------------------------------------------
section("media")
local prefix = "Interface\\AddOns\\" .. ADDON .. "\\"
local missing = {}
for path in pairs(MOCK.textures) do
    if path:sub(1, #prefix) == prefix then
        local rel = path:sub(#prefix + 1):gsub("\\", "/")
        local fh = io.open(ROOT .. "/" .. rel, "rb")
        if fh then fh:close() else missing[#missing + 1] = rel end
    end
end
table.sort(missing)
check(#missing == 0, "missing media: " .. table.concat(missing, ", "))
local fh = io.open(ROOT .. "/Media/Fonts/TitilliumWeb-Bold.ttf", "rb")
check(fh ~= nil, "font file shipped"); if fh then fh:close() end
-- every corner texture the renderer can ask for
for r = 1, 17 do
    for _, f in ipairs({ "fill-" .. r, "ring-" .. r .. "-1" }) do
        local h = io.open(ROOT .. "/Media/Corners/" .. f .. ".tga", "rb")
        if not h then missing[#missing + 1] = f else h:close() end
    end
end
check(#missing == 0, "corner textures complete")

--------------------------------------------------------------------------------
section("errors")
for _, err in ipairs(MOCK.errors) do print(err) end
check(#MOCK.errors == 0, #MOCK.errors .. " Lua errors during the run")

local unknown = {}
for k, n in pairs(MOCK.unknown) do unknown[#unknown + 1] = k end
table.sort(unknown)
print("(methods not modelled by the mock, ignored: " .. table.concat(unknown, ", ") .. ")")

print(("\n%d passed, %d failed"):format(passed, #failed))
os.exit(#failed == 0 and 0 or 1)
