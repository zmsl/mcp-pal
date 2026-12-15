# MCP Pal: design

Date: 2026-12-10. Status: draft for owner approval.

## Why

The owner ran a Forever Auras (WeakAuras port) group that swaps to the Manual Crowd Pummeler (MCP, item 9449), uses its
charge, recharges it with the 9-60 Battery Pack (item 274048) and swaps back. It works, but an aura cannot ship custom
art or a settings panel, and only aura users can install it. MCP Pal makes it a standalone addon on CurseForge: nicer
icons, options in the game's AddOns settings, and a wider audience.

## Goals

- One small frame (layout "Option A"): a large centre icon with a Swap button on the left and a Battery button on the
  right. Mock-ups: the design canvas boards "MCP Pal · Frame states", "Settings panel" and "Display styles". The settings panel follows the later options design (owner 2026-12-11, "ship it"): https://claude.ai/artifact/UM61QkG3HhTEBuPF1SdNog.
- Every click works in combat, including with Forever's map restrictions (secret values) forced on.
- Each button can also be pressed from a macro: `/click MCPPalSwap`, `/click MCPPalUse`, `/click MCPPalBattery`.
- Options in the game's Settings → AddOns panel.
- Released to CurseForge the same way as Hekili Forever: tag, review the draft, publish.

## Non-goals

- Other clients (Retail, Classic). Forever only (owner, 2026-12-10).
- More than one Pummeler, or other on-use weapons.
- Automation of any kind: every swap, use and recharge is a player click (game rules; also the Hekili rule).
- Translations. English only for the first release.

## Anti-goals

- A button that silently does nothing in combat. If an action cannot run, the player sees why (chat line, out of combat).
- Lua errors under map restrictions: every value that can be secret is checked with `issecretvalue()` before use.
- A frame that jumps, hides or resizes in combat (protected frames cannot change in combat).

## Approaches

1. **Plain addon, no libraries (chosen, owner 2026-12-10).** Small, loads fast, nothing to keep updated. The game's own
   `Settings` API gives the panel; the custom item slots are a few frames of our own.
2. Ace3 (AceConfig/AceDB). Saves writing the panel layout, but adds about 6 libraries for some checkboxes and a slider,
   and AceConfig cannot draw the drag-and-drop item slots anyway.
3. Keep it an aura. Rejected: no custom art, no settings panel, aura users only.

## What the player sees

**Centre (Use, `MCPPalUse`).** Shows the main-hand weapon. Click: `/use 16` (uses the Pummeler when it is equipped).
- With the Pummeler equipped: charges under it (owner 2026-12-11). Default "Bar": a tab in the icon's own material hanging from its bottom (icon width, a quarter of its height) with three set-in slots, gold when charged. "Pips": the mock-up's three bordered gold circles. Both hide when charges cannot be read.
- After a use: a 30 s countdown on the icon (simple timer from the click; the Haste buff lasts 30 s).
- Animated electric border when the next useful click is here: Pummeler equipped, not used since equipping, charges left.

**Left (Swap, `MCPPalSwap`).** One toggle: first click equips the swap-in item (default 9449), the next click equips the
saved weapon(s) back (main hand, and off hand if there was one).
- The weapons to go back to are saved out of combat whenever the Pummeler is not equipped. At login with the Pummeler
  already equipped, "back" is the Default weapon setting; if that is empty, a click prints why nothing happened.
- Greyed while the Haste countdown runs. Electric border when swapping is the next useful click: not on the Pummeler and
  it has charges, or on it, used, and the countdown is over.

**Right (Battery, `MCPPalBattery`).** `/use item:274048`. Count of Battery Packs in the corner; greyed at 0.

**Border rule.** "Glow only in boss fights" (default on) limits every electric border to boss encounters.

**Tooltips.** Each button has a tooltip: name, what a click does, and its `/click` macro line (board "Frame states").

**Moving.** Unlocked (out of combat only): dashed gold outline and a "MCP Pal · drag to move" tab; drag to move.
Locking again hides the outline. Position and scale are saved.

## Settings (Settings → AddOns → MCP Pal; `/mcppal` opens it)

Saved per character (owner, 2026-12-10): `SavedVariablesPerCharacter: MCPPalDB`.

Current panel (owner-approved options design, https://claude.ai/artifact/UM61QkG3HhTEBuPF1SdNog, plus later owner
requests, the friend's alert update integrated 2026-12-13, and the 1.1 layout options, board "Proposed 1.1 panel",
approved 2026-12-14):

| Section | Setting | Default |
|---|---|---|
| Frame | Lock position | on |
| Frame | Scale (50-200%) | 100% |
| Frame | Opacity (0-100%) | 100% |
| Frame | Reset position (button; also resets the alert icons) | |
| Frame | Minimap button | on |
| Visibility | Show in: Anywhere, Party or raid, Raid only (never battlegrounds or arenas; hides the alerts too; unlocked always shows) | Anywhere |
| Buttons | Show Swap, Show Use, Show Battery (all off: no frame; macros and alerts still work) | on |
| Buttons | Middle button: Use or Swap (the other sits left, Battery right; charges, swipe and countdown stay on Use) | Use |
| Buttons | Middle size (32-96 px), Side size (20-64 px), Spacing (0-24 px) | 56, 32, 8 |
| Buttons | Side icons: Top, Middle, Bottom | Middle |
| Look | Icon style: Game, Plain, Gilded, Engraved, Badge | Engraved |
| Look | Icon zoom (0-30%, Game style only; the alerts follow) | 0% |
| Look | Charges: Bar or Pips | Bar |
| Look | Cooldown numbers | on |
| Look | Animated border | on |
| Glow | In combat only | on |
| Glow | Boss fights only | on |
| Alerts | Swap-back alert, Swap-back size (50-300%) | on, 100% |
| Alerts | Out-of-charges alert, Out-of-charges size (50-300%) | on, 100% |
| Alerts | Test alerts (button; also `/mcppal testwarn`) | |
| Weapons | Swap-in weapon (item slot) | 9449 |
| Weapons | Default weapon (item slot) | empty |

**Alert icons** are plain frames apart from the main frame, so they show and hide in combat and are not clickable.
Swap back (`Logic.swapBack`): Pummeler equipped, Haste over, and used since equipping or empty. Out of charges: the
Pummeler reads 0 charges; it glows only with a battery in the bags (grey without), as the Battery button. Neither is
gated by the Glow options; both follow Show in. Both draw in the icon style, glow with the Animated border setting, and show grey with
"drag to move" while unlocked.

**Item slots** look like bag slots: a filled slot shows the item's icon and its tooltip on hover; an empty slot shows a
dashed "+". Fill it by dragging an item onto it or by typing an item ID in the box beside it; the × button clears it.
Settings changed in combat apply when combat ends (button attributes cannot change in combat).

## Icon styles

- **Game icons:** the items' own textures (centre = your weapon's icon, Swap = a stock swap icon, Battery = its icon).
- **Plain, Gilded, Engraved, Coloured badge:** our icon set, drawn from game-icons.net shapes (CC BY 3.0, by Lorc and
  Delapouite) in four treatments: plain white on black; gold on a dark tile with a bronze rim; ivory on a slate tile;
  white on a colour tile per job (blue Swap, amber Pummeler, green Battery, grey weapons).
- Shapes: Pummeler = flanged mace (Delapouite); Swap = switch-weapon (Delapouite); Battery = batteries (Lorc); weapon
  types (Lorc): staff, spiked mace, broadsword, battle axe, plain dagger, punch (fist), halberd (polearm).
- **Weapon type** for the centre comes from `C_Item.GetItemInfoInstant` (class 2 = weapon, subclass): 0/1 axe, 4/5 mace,
  6 polearm, 7/8 sword, 10 staff, 13 fist, 15 dagger; the Pummeler (9449) always uses its own shape. Any other weapon
  falls back to the item's own icon.
- **Art pipeline:** the SVG sources live in the repo; a script renders them to 64×64 TGA files for each treatment
  (`rsvg-convert` + Pillow). The rendered TGAs are committed so the packager needs no tools. Source art and a CREDITS file
  stay in the repo; the credit line also ships in the addon folder and the README.
- **Glow** (owner 2026-12-11, replacing the home-made 4-frame electric border): the game's own spell alert,
  `ActionButtonSpellAlertTemplate`, on a plain, non-secure child frame over the button, so it may show, hide and animate
  in combat. Sized as the game sizes it for a 45 px action button (1.4x the button). "Animated border" off shows the
  template's steady glow (`ProcAltGlow`). "In combat only" (default on) and "Boss fights only" (default on) both gate it. The Battery button glows when the Pummeler (equipped or in the bags) reads 0 charges and a battery is in the bags; that glow ignores both options (owner 2026-12-11).

## How it works (proven in the aura)

- Three `SecureActionButtonTemplate` buttons, created once at load, always shown, fixed sizes, never re-anchored in
  combat. `RegisterForClicks("AnyUp", "AnyDown")` and `useOnKeyDown = false`, so mouse clicks act whatever the
  `ActionButtonUseKeyDown` setting is, and `/click Name` (a release only) acts too.
- Use and Battery: `type = macro` with `macrotext` `/use 16` and `/use item:274048`.
- Swap: a stateful toggle in a secure snippet (`SecureHandlerWrapScript` on `OnClick`), which can change attributes in
  combat: it flips between `/equip item:<swap-in>` and the saved "back" macro (`/equip item:X` plus
  `/equipslot 17 item:Y`). Out of combat the addon re-saves "back" and re-syncs the toggle with what is equipped.
- Charges: read from tooltip lines (`C_TooltipInfo.GetInventoryItem` for slot 16, else `GetBagItem` over bags 0-4 for
  item 9449), matching `^(%d+) Charges?` and "No charges"; unreadable or secret gives "unknown".
- Boss check: `C_InstanceEncounter.IsEncounterInProgress()`, secret-guarded.
- Updates on events (`PLAYER_EQUIPMENT_CHANGED`, `BAG_UPDATE_DELAYED`, `PLAYER_REGEN_ENABLED/DISABLED`,
  `ENCOUNTER_START/END`, `PLAYER_ENTERING_WORLD`) plus a light timer only while the countdown runs.

## Releases (copied from Hekili Forever)

- `.pkgmeta` (`package-as: MCPPal`, ignore dev files), BigWigsMods packager.
- `release.yml` on a `v*` tag: package with `-d`, check the zip, write release notes, create a draft GitHub release.
- `publish.yml` when the release is published: upload the zip to CurseForge (`tools/cf_upload.py`, secret `CF_API_KEY`),
  optional Discord post.
- Owner to do before the first release: create the CurseForge project and give its ID; add the `CF_API_KEY` secret
  (optionally `ANTHROPIC_API_KEY` for release notes and a Discord webhook).

## Checks

- `luacheck` and unit specs (busted, with a small stub of the game API) for the logic: charge parsing, the border rules,
  weapon-type mapping, the swap "back" macro text, settings defaults and migration.
- A CI workflow runs them on every push.
- In-game test by the owner with map restrictions forced: each button by mouse and by macro, in and out of combat.

## Calls made (not discussed; correct any)

- Repository `zmsl/mcp-pal`, private for now.
- Licence: MIT for our code; icons stay CC BY 3.0 with credit.
- Addon folder and global names: `MCPPal`, `MCPPalDB`, buttons `MCPPalUse`/`MCPPalSwap`/`MCPPalBattery`.
- Engraved is the default style. English only. `/mcppal` slash command opens the settings.
- Battery item ID is fixed (274048), not a setting.

## Answers to the builder check (my calls unless marked)

1. **"The Pummeler" is the Swap-in weapon setting** (default 9449). Charges, pips, countdown, border rules and "save
   back when it is not equipped" all key on that item ID. Charge text is read the same way for any item. Only item 9449
   gets the flanged-mace shape; any other swap-in gets the shape of its weapon type.
2. **"Back"** is whatever was in the main hand and off hand, seen out of combat while the swap-in was not equipped.
   Default weapon is a main hand only, used only when nothing has been seen yet (e.g. login with the Pummeler on); then no
   off hand is restored. Two-handers need nothing special: `/equip` replaces both hands. If a back item is no longer in
   the bags, the click does what the game does (nothing) and, out of combat, prints the reason in chat.
3. **Greyed is cosmetic.** A greyed Swap or Battery still acts on click, as in the aura (no gate in the snippet).
4. **The 30 s countdown** starts on a Use click (mouse or macro) only while the swap-in is equipped and its charges are
   above 0 or unknown. "Used since equipping" resets each time the swap-in is equipped. Neither survives /reload or
   relog (the aura behaves the same; the buff is gone after 30 s anyway).
5. **Mock-ups** are in `docs/design/mockups/` (design-canvas HTML: open them in a browser, or read the inline styles for
   sizes and colours): Frame states (`PalFrame`), Settings panel (`PalSettings`), Display styles (`FoundIcons`), and the
   icon treatments (`GiIcon`). `docs/design/icon-treatments.png` is a rendered sheet. Frame sizes: centre 56 px, Swap
   and Battery 32 px, 6-10 px gaps. The Game icons swap icon is file ID 638663 (`inv_pet_swappet`), as in the aura.
6. **CurseForge target:** TOC `## Interface: 16001`; upload as game version "1.60.1", game version type 88568 (WoW
   Forever), as Hekili's `tools/cf_upload.py` does.
7. **Release tools:** copy Hekili's `check_package.sh`, `release_notes.py` and `cf_upload.py`, trimmed to one addon.
   `ANTHROPIC_API_KEY` is optional: without it the notes are the commit subjects since the previous tag.
8. **Art:** the game-icons.net SVGs are in `art/game-icons/` with `CREDITS.txt`, and `art/gi_build.py` plus
   `art/GiIcon.tpl.html` hold the four treatments to port to the TGA renderer. CC BY 3.0 needs only attribution (in the
   addon folder, README and CurseForge description); CurseForge allows CC BY assets.

## Left to the builder

File layout, the exact settings-panel code, texture sizes beyond 64×64, the stub API shape for tests, and CI tool
versions.
