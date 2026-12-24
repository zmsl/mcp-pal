# MCP Pal

One small frame for the **Manual Crowd Pummeler** in WoW Forever: swap it in, fire its Haste charge,
recharge it with a 9-60 Battery Pack, and swap back to your weapon. Every click works in combat.

## Features

- **Swap** (left): one click equips the Pummeler, the next puts your weapon (and off-hand) back.
- **Use** (centre): shows your main-hand weapon. Click to use the Pummeler, with a 30-second Haste
  countdown and charge pips.
- **Battery** (right): uses a 9-60 Battery Pack to restore charges, with a count of how many you carry.
- **Glow** on the button you need next: the game's own spell-alert glow. By default it only shows in combat in boss fights. The Battery button glows anywhere when the Pummeler is empty and you carry a battery.
- **Out of the way:** the frame hides while you have no Pummeler equipped or in your bags (unlock it to place it anyway).
- **Alert icons:** two big, movable icons of their own. Swap back shows your weapon when the Pummeler's Haste
  is over (or it is empty); Out of charges shows the battery when it needs recharging. They glow, ignore the
  glow's combat and boss options, and can each be turned off or resized. Unlock the frame to drag them;
  "Test alerts" (or `/mcppal testwarn`) shows both for 5 seconds.
- **Sounds:** a chime 3 seconds before the Haste ends, then a loud swap sound when it does (Klaxon, Air horn,
  Beeps, Siren, Sonar or the game's raid warning), on the Master channel so you hear it with effects turned down.
- **Alert text:** a big movable line that counts the Haste down from "MCP 30" and then says SWAP WEAPON until you
  swap. Each part can be turned off, and the text resized.
- **Show only what you use:** hide any of the three buttons. With all three hidden the frame is gone, and the
  macros and alert icons still work.
- **Your layout:** put Use or Swap in the big middle slot, size the middle and side buttons, set the spacing,
  and line the side icons up with the middle one's top, centre or bottom.
- **Show where you want it:** anywhere, only in a party or raid, or only in a raid (never in battlegrounds or
  arenas for the last two). The alert icons follow the same rule.
- **Icon zoom** for the Game style: crops the item icons' grey edge.
- **Minimap button:** left-click opens the options, right-click locks or unlocks, drag moves it.
- **Counts every use:** a Use click during the equip lockout or cooldown starts no countdown, and a use from
  your own macro or keybind is counted when the charge drops.
- **Macro friendly:** `/click MCPPalSwap LeftButton 0`, `/click MCPPalUse LeftButton 0`,
  `/click MCPPalBattery LeftButton 0` (keep `LeftButton 0`: without it a keybind can't press the button when you
  cast on key down). Copy them from the options. A macro of your own with `/use`? End it with `/mcppal start`.
  One key to equip and use:

  ```
  #showtooltip Manual Crowd Pummeler
  /equip Manual Crowd Pummeler
  /use Manual Crowd Pummeler
  /mcppal start
  ```
- **Five icon styles:** Game icons, Plain, Gilded, Engraved or Coloured badge. Weapon art follows your
  weapon's type.
- **Settings** under Options → AddOns → MCP Pal, or type `/mcppal`:
  - Lock and move the frame, and scale it; choose where it shows.
  - Pick the middle button, button sizes and spacing.
  - Pick the icon style and choose an animated or a steady glow.
  - Set the swap-in and default weapons by dragging an item into a slot or typing its item ID.
- **Per character:** every character keeps its own weapons and settings.

## How the countdown starts

In combat the game hides the Pummeler's charges from addons, so MCP Pal starts the 30-second countdown, the alerts
and the sounds only from a use it can see:

- the **Use** button, or a macro with `/click MCPPalUse LeftButton 0`;
- your **own `/use` macro** ending in `/mcppal start`.

A use from your own macro without that line, or from the item dragged to your bar, is only counted out of combat.

## Requirements

World of Warcraft Forever.

## Credits

Icons from [game-icons.net](https://game-icons.net) by Lorc and Delapouite, licensed
[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/).

## Download

[MCP Pal on CurseForge](https://www.curseforge.com/wow/addons/mcp-pal)

## Licence

MIT for the code; the icons are CC BY 3.0 (see above).
