-- Fresh install (no saved variables): load, open every tab, poke everything.
--   lua5.1 tests/fresh.lua
local ROOT = (arg and arg[1]) or "."
dofile(ROOT .. "/tests/wowmock.lua")
MOCK.version = "2.0.0"
local ns, files = {}, {}
for line in io.lines(ROOT .. "/JulsanityUI_DataBars.toc") do
    if not line:match("^%s*#") and line:match("%.lua%s*$") then files[#files + 1] = line:gsub("\\", "/"):gsub("%s+$", "") end
end
for _, f in ipairs(files) do assert(loadfile(ROOT .. "/" .. f))("JulsanityUI_DataBars", ns) end
JulsanityDataBarsDB = nil
MOCK.addon:OnInitialize(); MOCK.addon:OnEnable(); MOCK.FlushTimers()
ns.Window:Toggle()
local function walk(f, out) out = out or {}; for _, c in ipairs(f._children or {}) do if c._kind then out[#out + 1] = c end; walk(c, out) end; return out end
for _, tab in ipairs(ns.Config.PAGES) do
    ns.Window:SelectTab(tab)
    for _, w in ipairs(walk(ns.Window.child)) do
        if w._kind == "check" then MOCK.fire(w, "OnClick"); MOCK.fire(w, "OnClick")
        elseif w._kind == "slider" then w:Drag(w:GetValue()) end
    end
    MOCK.FlushTimers()
end
-- every bar, every per-bar tab
for i = 1, 9 do ns.Window:AddBar() end
for i = 1, #ns.BARS do
    ns.Window:ShowBar(i)
    for _, tab in ipairs({ "Layout", "Appearance", "DataTexts" }) do ns.Window:SelectTab(tab) end
end
MOCK.FlushTimers()
for _, e in ipairs(MOCK.errors) do print(e) end
print(#MOCK.errors == 0 and "fresh install: OK (" .. #ns.BARS .. " bars)" or ("fresh install: " .. #MOCK.errors .. " errors"))
os.exit(#MOCK.errors == 0 and 0 or 1)
