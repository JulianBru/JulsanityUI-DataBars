# JulsanityUI DataBars

<p align="center">
  <img src="JulsanityUI_Logo_cropped.png" alt="JulsanityUI DataBars logo" width="240">
</p>

A configurable **DataText bar** for Retail World of Warcraft that lives natively
inside **EllesmereUI**. It reproduces the ElvUI DataText *experience* — clock,
gold, durability, FPS/latency, item level, bags, reputation, Mythic+, spec, and
more — as **native implementations**, with **no dependency on ElvUI**.
Everything is configured from an EllesmereUI-styled options window and moved with
EllesmereUI's Unlock/Edit mode.

---

## Features

- **Two independent bars.** A main bar and a dedicated minimap bar, each with its
  own layout, appearance, behaviour, slots and anchor. The minimap bar
  auto-matches the minimap width and sits directly beneath it by default (still
  freely movable in Unlock mode).
- **Native DataTexts** (no ElvUI required, no ElvUI ever loaded):
  - *System:* Time, Coordinates, System (FPS/MS), Durability
  - *Character:* Gold, Item Level, Experience, Movement Speed, Bag Space, Reputation
  - *Social:* Friends, Guild, Mail
  - *PvE:* Mythic+ Score, Mythic+ Keystone, Great Vault, Specialization, Loot Spec, Difficulty
- **Cross-character gold** in the Gold tooltip: via **Syndicator** (Baganator),
  grouped by faction (Alliance/Horde) with class-coloured names, per-faction
  subtotals, the live Warband bank balance and a grand total. Falls back to
  **EllesmereUI Bags'** gold tracker, then to the current character only. Data is
  read live and never stored in this addon's SavedVariables.
- **Interactive DataTexts:** e.g. Difficulty (click to change dungeon/raid
  difficulty), Specialization (right-click to set loot spec), Loot Spec (click to
  choose the loot specialization).
- **Layout:** width, width offset, height, padding, spacing, orientation
  (horizontal/vertical), growth direction (left/right/up/down), automatic sizing
  (main bar follows the chat width, minimap bar the minimap width).
- **Appearance:** font, size, outline, text colour, background colour **and
  background texture** (LibSharedMedia statusbar), border (size + colour), shadow,
  transparency, mouseover fade, combat auto-hide.
- **Behaviour:** slot count, per-slot DataText selection and order, lock, snap.
- **Profiles:** own SavedVariables and a modular multi-profile system
  (independent of both ElvUI and EllesmereUI's profile store), with
  create/copy/delete/reset/switch and LibDeflate-compressed import/export.
- **Native EllesmereUI integration:** EllesmereUI-styled widgets, accent colour,
  pixel-perfect borders, and per-bar anchors registered in Unlock/Edit mode.

---

## Requirements

- **Retail WoW** (Interface 120107 / 120200, i.e. 12.1.7 and 12.2.0). Classic is not supported.
- **EllesmereUI** (hard dependency — styling, widgets, unlock mode).
- *Optional:* **Syndicator** (Baganator) or **EllesmereUI Bags** for
  cross-character gold in the Gold tooltip.

ElvUI is **not** required and is never loaded or called.

---

## Installation

1. Copy the `JulsanityUI_DataBars` folder into
   `World of Warcraft/_retail_/Interface/AddOns/`.
2. Restart the game (or `/reload`).

No EllesmereUI patch is required: the options live in a **standalone,
EllesmereUI-styled window**. (If you additionally add `JulsanityUI_DataBars = true`
to EllesmereUI's `RegisterModule` allow-list, a bonus entry also appears in the
EllesmereUI options sidebar — optional.)

---

## Usage

Open the configuration in any of these ways:

- `/jdbar` (or `/jdbar config`)
- **Options → AddOns → "JulsanityUI DataBars"** → the centered button
- EllesmereUI options → **DataBars** (only if the optional allow-list line is added)

Move a bar via EllesmereUI **Unlock/Edit mode** (drag the bar's anchor).

**Slash commands**

- `/jdbar` — open the options window
- `/jdbar reset` — reset all bar positions to default
- `/jdbar debug` — toggle debug mode
- `/jdbar debug dump` — print the recent debug log

The options window has six tabs: **General**, **Layout**, **Appearance**,
**DataTexts**, **Profiles** and **About**. Pick the bar to edit in the **Bar**
selector at the bottom left (it grows with the bar names; when they no longer
fit, arrows or the mouse wheel page through them; **+** adds one, right-click a bar to rename or remove it). On the
DataTexts tab, drag slots to reorder them and click one to set it up.

---

## Project structure

```
JulsanityUI_DataBars/
├── JulsanityUI_DataBars.toc      Load order + metadata
├── Core/
│   ├── Init.lua                  Namespace, version, bar definitions, constants
│   ├── Database.lua              SavedVariables + per-bar multi-profile system
│   └── Core.lua                  Lifecycle boot + slash commands
├── Utils/
│   ├── Utils.lua                 Pure helpers (numbers, colour, tables)
│   └── Debug.lua                 Toggleable debug logger
├── API/
│   ├── Events.lua                Internal pub/sub message bus
│   └── API.lua                   Public internal API + event wiring
├── Integration/
│   └── EllesmereUI.lua           The only external API surface (adapter)
├── DataTexts/
│   ├── Engine.lua                DataText spec format, registration, binding
│   ├── Registry.lua              Sorted/categorised index for the config UI
│   ├── DT_System.lua             Time, Coordinates, System, Durability
│   ├── DT_Character.lua          Gold, Item Level, XP, Speed, Bags, Reputation
│   ├── DT_Social.lua             Friends, Guild, Mail
│   ├── DT_PvE.lua                Mythic+ Score/Keystone, Great Vault, Spec, Loot Spec
│   └── DT_Difficulty.lua         Dungeon/raid difficulty (click to change)
├── Modules/
│   ├── Slot.lua                  Per-bar slot frame factory + pools
│   ├── Renderer.lua              Appearance + text styling (per bar)
│   ├── Anchor.lua                Per-bar position + EllesmereUI unlock elements
│   ├── Visibility.lua            Mouseover fade + auto-hide (per bar)
│   └── Bar.lua                   Bar instances + layout engine
├── Config/
│   ├── ImportExport.lua          Profile serialization (export/import strings)
│   ├── Profiles.lua              Profile management actions
│   ├── Options.lua               Option pages + EllesmereUI widgets
│   └── Window.lua                Standalone options window + Options→AddOns entry
├── Locales/
│   ├── enUS.lua                  Default locale (source language)
│   └── deDE.lua                  German
├── README.md
├── CHANGELOG.md
└── LICENSE.txt
```

---

## Credits

- **EllesmereUI** by Ellesmere — the UI suite this addon is built for and styled
  after. All of the look & feel (accent colour, widgets, pixel-perfect borders,
  Unlock/Edit mode) comes from EllesmereUI, and all rights to it belong to
  Ellesmere. This addon is an independent companion and is not affiliated with or
  endorsed by EllesmereUI.
- **Syndicator** (part of **Baganator** by plusmouse) — optional source for
  cross-character and Warband gold data, read live via its public API.
- **EllesmereUI Bags** — optional fallback source for cross-character gold when
  Syndicator is not installed.
- **LibSharedMedia-3.0** — fonts and statusbar textures (bundled with EllesmereUI).
- **LibDeflate** — profile import/export string compression (bundled with EllesmereUI).
- **ElvUI** — feature/UX reference only. ElvUI is **never** a dependency and is
  never loaded or called; the DataTexts here are native re-implementations.

Thanks to Ellesmere for the UI foundation, and to the addon community whose
DataText implementations inspired this project.

---

## License

See `LICENSE.txt`. Copyright © 2026 CheersItsJulian — all rights reserved
(private modifications only). All rights to EllesmereUI belong to its own
author(s); this addon merely integrates with it.
