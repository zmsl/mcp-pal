# In-game checklist

Run with restrictions forced (the addon-restriction CVars on), on a character with a Manual Crowd Pummeler and a 9-60 Battery Pack.

## Buttons
- [ ] Swap, Use and Battery: each by mouse and by `/click MCPPalSwap LeftButton 0`, `/click MCPPalUse LeftButton 0`, `/click MCPPalBattery LeftButton 0`, out of combat and in combat.
- [ ] Two `/click MCPPalSwap LeftButton 0` presses go to the Pummeler and back.

## Swap
- [ ] Log in with the Pummeler equipped and Default weapon empty: Swap says why it cannot go back. Then set a Default weapon and swap back.
- [ ] Swap with an off hand equipped, and with a two-hander: the off hand returns only when there was one.
- [ ] Change the swap-in item in combat: it saves at once and applies after combat.
- [ ] Swap tooltip wording while the Pummeler is equipped.

## Use
- [ ] The 30-second countdown starts on click; a `/reload` mid-countdown clears it (by design).
- [ ] In combat with restrictions forced: swap in, press Use: does the countdown start and the Swap button grey?
- [ ] Use that fails (cooldown or GCD): the countdown does not start (or restarts correctly).
- [ ] Cooldown swipe on the Pummeler icon: equip it out of combat, a 30 s swipe; press Use, a swipe matching the game's cooldown (about 3 min); swap away and back mid-cooldown, the longer one shows. Repeat in combat with restrictions forced.
- [ ] Opacity: drag to 0%, the frame vanishes but clicks and `/click` macros still work; 50% fades it evenly; survives `/reload`.
- [ ] Settings panel (`/mcppal`): matches the design canvas (sections Frame, Visibility, Buttons, Look, Glow, Alerts, Weapons, Macros; label column; picture tiles for style and charges); scrolls to the macros; nothing clipped at the right edge; tiles, sliders, slots and × all work.
- [ ] Glow: with In combat only and Boss fights only both unticked, Swap glows (Pummeler in bags) and Use glows (Pummeler equipped, unused) out of combat. With In combat only ticked, the glow appears on pulling a mob and goes on leaving combat. `/mcppal status` second line shows the glow inputs.
- [ ] Battery glow: Pummeler at 0 charges (equipped, then in bags) with a battery in the bags: Battery glows out of combat and outside boss fights; recharging (charges > 0) or no batteries left: it stops.
- [ ] Side icons (Buttons): Top, Middle and Bottom line Swap and Battery up with the Use icon's top edge, centre and bottom edge; the choice sticks after `/reload`; changed in combat it applies when combat ends.
- [ ] Cooldown numbers (Look, default on): after the 30 s haste countdown ends, the Use icon shows the cooldown left ("2m", then seconds) until the swipe ends; unticked, the swipe shows no number. The haste countdown still shows either way.
- [ ] Hidden without a Pummeler: bank or vendor the Pummeler and the frame hides; take it back and it shows; equipped it shows; Lock position unticked shows the frame anyway; looting it mid-fight shows the frame when combat ends.
- [ ] Charge pips and the pips/outline look.

## Border
- [ ] Electric border on the next button needed; animated border off stops the animation.
- [ ] Boss only on and off, in a boss fight and outside one.

## Frame and settings
- [ ] Each of the five icon styles.
- [ ] Lock, unlock and drag, scale, reset.
- [ ] Combat starts mid-drag while unlocked: the frame stops moving (StopMovingOrSizing), no error.
- [ ] Settings labels do not clip (panel at default and wide sizes).
- [ ] Lock, scale and reset changed in combat apply after combat.

## Alerts, buttons, minimap (friend's update, integrated 2026-12-13)

- [ ] Swap-back alert: use the Pummeler; when the 30 s Haste ends the alert icon (your weapon, in your icon style) shows and glows, in and out of combat; swap back or use again and it goes. Equip an empty Pummeler: it shows.
- [ ] Out-of-charges alert: Pummeler at 0 charges (equipped or in bags): the battery alert shows, glowing with a battery in the bags, grey with none; recharge and it goes.
- [ ] Unlock (panel or minimap right-click): both alerts show grey with "drag to move"; drag them; lock; `/reload` keeps their places; Reset position puts them back.
- [ ] Sizes: each alert's size slider (50-300%) resizes only that icon.
- [ ] Test alerts button and `/mcppal testwarn`: both alerts for 5 s.
- [ ] Show Swap / Use / Battery: each hides its button (and its glow, and the charge bar with Use); all three hidden removes the frame; the `/click` macros still work.
- [ ] Use click during the 30 s equip lockout: no countdown starts. Use from your own macro or keybind: countdown and swipe start when the charge drops.
- [ ] Minimap button: shows the Pummeler; left-click opens/closes options; right-click toggles the lock; drag moves it around the edge and the place survives `/reload`; the Minimap button checkbox hides it.

## Sounds, alert text, /mcppal start

- [ ] Use the Pummeler: the ready-check chime at about 27 s, the chosen swap sound at 30 s, once each. With game sound
  effects muted (Master up), both still play. Swap back before 30 s: no swap sound.
- [ ] Equip an empty Pummeler without using it: the swap-back alert shows, no sound.
- [ ] Sounds off: nothing plays. Chime off: only the swap sound. Each of the six swap sounds plays when clicked.
- [ ] Alert text: "MCP 30" counting down, then "SWAP WEAPON" until you swap; Alert text and Countdown boxes; Text
  size 50-300%; unlocked it shows faded with an outline to drag; `/reload` keeps its place; Reset position.
- [ ] Show in Raid only, solo: no text, no sounds. Test alerts shows the text anywhere and plays the swap sound.
- [ ] The example macro (`/equip`, `/use`, `/mcppal start`), in combat with restrictions forced: first press equips,
  no countdown; after the 30 s lockout the next press uses it, countdown + text + sounds; at 30 s the alert, text and
  sound; swap back clears them. Pressed during the lockout or the 3 min cooldown: no countdown (or one that vanishes
  within a second).
- [ ] Cast on key down (ActionButtonUseKeyDown 1, the default): keybound `/click MCPPalUse LeftButton 0`, Swap and
  Battery each fire, with the buttons shown and hidden. A bare `/click MCPPalUse`: nothing fires and no countdown
  starts; a bare `/click MCPPalSwap`: nothing, and the next `LeftButton 0` click still goes the right way.
- [ ] Cast on key up (`/console ActionButtonUseKeyDown 0`): bare and `LeftButton 0` clicks both fire.
- [ ] Options macros: click one, it is all selected; Ctrl+C copies it; typing or deleting puts it back.
- [ ] Known: `/equip Manual Crowd Pummeler` and `/click MCPPalUse LeftButton 0` in one macro (either order, or the
  equip behind `[noequipped:Two-Handed Maces]`) does not fire the Pummeler, while the click alone does. Cause unknown.
- [ ] Options panel at default and narrow sizes: every hint wraps inside the panel; the example macro shows on four
  lines; a long weapon name is cut before the × button.
- [ ] `/mcppal status` fourth line shows sounds, text and "assumed equipped".

## Layout, zoom, visibility (1.1)

- [ ] Defaults after updating: the frame looks exactly as in 1.0.4 (Use big in the middle, Swap left, Battery right, same sizes and gaps).
- [ ] Middle button Swap: Swap is big in the middle, Use small on the left with its charge bar or pips, cooldown swipe and countdown shrunk to fit; Battery on the right. Back to Use restores 1.0.4. No error either way.
- [ ] Middle size, Side size, Spacing sliders: buttons, glows and the frame outline (unlocked) resize live; Side icons Top/Middle/Bottom still line up; changes made in combat apply when combat ends; all survive `/reload`.
- [ ] Icon zoom: greyed out for the drawn styles; with Game style, 0% shows the item icons' grey edge, ~8% removes it, 30% crops close; the alert icons follow; switching to a drawn style shows its art whole.
- [ ] Show in, Party or raid: solo the frame and alerts hide; join a party (or a raid) and they show; in a battleground or arena they hide. Raid only: a party hides them, a raid shows them. Unlocked always shows the frame. Joining a group mid-fight shows the frame when combat ends.
- [ ] `/mcppal status` third line shows the layout, zoom and Show in, with "here" true or false.
