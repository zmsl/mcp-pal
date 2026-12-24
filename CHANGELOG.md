# Changelog

## Unreleased

- **Sounds** (Options → Alerts): a chime 3 seconds before the Haste ends, and a swap sound when it ends, the moment
  the swap-back alert comes on. Pick the swap sound: Klaxon, Air horn, Beeps, Siren, Sonar or Raid horn (click one to
  hear it). They play on the Master channel, follow Show in, and stay quiet for an empty Pummeler you haven't used
  or one you swapped off before the end.
  `/mcppal testsound` plays both; Test alerts plays the swap sound.
- **Alert text** (Options → Alerts): a big movable line counting the Haste down from "MCP 30", then "SWAP WEAPON"
  until you swap. Turn the text or its countdown off, and size it. Unlock the frame to drag it; Reset position
  puts it back.
- **The Use button counts in combat** even when the game hides your main hand: it takes the Pummeler as equipped,
  and its cooldown tells a real use (3 min) from the press that only equipped it (30 s lockout). A moment after a
  counted use it checks again, and takes the countdown back if the Pummeler never went on its cooldown.
- **`/mcppal start`** for your own Pummeler macro: put it last, after `/use`. Same rules as the Use button. The
  options show it in a one-key equip-and-use example.
- **How the countdown starts** is now said where you'll see it: a note at the top of the options, a line under
  the Use macro, and the Use button's tooltip. In combat only the Use button, `/click MCPPalUse` or a macro ending in
  `/mcppal start` start it.
- **Fixed: `/click` macros did nothing from a keybind when you cast on key down** (the game's default). The buttons
  act on the release, and a bare `/click` arrives as a press then. The macros MCP Pal shows now end in
  `LeftButton 0`, which makes it a release; and a bare `/click` no longer moves the Swap toggle or counts a use
  without the button acting. The One key macro (equip, then use, then `/mcppal start`) is in the options.
- **Copy the macros:** click one in the options to select it, then Ctrl+C. They can't be edited there.
- **Fixed:** grey help text in the options ran past the right edge; it now wraps inside the panel. Long weapon
  names stop short of the × button, which stays on the panel's right edge.

## v1.1.0

## New in 1.1.0

- **Your layout** (Options → Buttons):
  - **Middle button:** put Use or Swap in the big middle slot. The other one sits left, Battery right. The Pummeler's charges, cooldown and countdown stay on Use wherever it sits.
  - **Middle size**, **Side size** and **Spacing** sliders.
  - **Side icons** (Top / Middle / Bottom) has moved here from Look.
- **Show in** (Options → Visibility): Anywhere, Party or raid, or Raid only.
  - The last two never show in battlegrounds or arenas, and they hide the alert icons too.
  - Unlock the frame to see it anywhere while you place it.
- **Icon zoom** (Options → Look): crops the grey edge off the Game style's item icons. The alert icons follow it.
- `/mcppal status` now also prints your layout and visibility settings.

With the default settings, the frame looks exactly as it did in 1.0.4.

Thanks to SuperWog for the ideas.

## v1.0.4

- **Alert icons:** two big, movable icons of their own, drawn in your icon style.
  - **Swap back** shows your weapon, glowing, once the Pummeler's Haste is over or it's empty.
  - **Out of charges** shows the battery when the Pummeler needs recharging (grey if you have no batteries).
  - Each can be turned off or resized (Options → Alerts). Unlock the frame to drag them. **Test alerts** or `/mcppal testwarn` shows both for 5 seconds.
- **Show only what you use:** hide any of the Swap, Use and Battery buttons (Options → Buttons). With all three hidden the frame is gone; the macros and alerts still work.
- **Minimap button:** left-click opens the options, right-click locks or unlocks, drag moves it.
- **Fixed:** a Use click during the equip lockout or cooldown no longer starts a countdown, and a use from your own macro or keybind is now counted.

## v1.0.3

- **Out of the way:** the frame hides while you have no Manual Crowd Pummeler equipped or in your bags, and comes back when you do. Untick Lock position to show it anyway for placing. Picked up mid-fight, it appears when combat ends.

## v1.0.2

- **Cooldown numbers** (new option under Look, on by default): while the Pummeler's cooldown swipe runs, the Use icon shows the time left, "3m" and then seconds, like the game's action buttons. The 30-second Haste countdown still takes the spot while it runs.

## v1.0.1

First release of MCP Pal: one small frame for the **Manual Crowd Pummeler** in WoW Forever.

- **Swap** (left): one click equips the Pummeler, the next puts your weapon and off-hand back.
- **Use** (centre): fires the Pummeler's Haste, with a countdown, a cooldown swipe and its charges shown under the icon (bar or pips).
- **Battery** (right): uses a 9-60 Battery Pack to recharge it, with a count of how many you carry.
- **Glow** on the button you need next, using the game's own spell-alert glow. Options: in combat only, boss fights only, animated or steady. The Battery button glows anywhere when the Pummeler is empty and you carry a battery.
- **Works in combat**, and from macros: `/click MCPPalSwap`, `/click MCPPalUse`, `/click MCPPalBattery`.
- **Five icon styles:** Game, Plain, Gilded, Engraved, Badge.
- **Settings** (`/mcppal` or Options → AddOns → MCP Pal): lock and move, scale, opacity (down to invisible), side icons top/middle/bottom, and your swap-in and default weapons.
