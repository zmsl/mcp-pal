# Deferrals (open items after the 1.0 build, 2026-12-10)

Each line: what, why it waits, trigger, status. Update the line when its trigger fires.

| What | Why it waits | Trigger | Status |
|---|---|---|---|
| Is `GetInventoryItemID("player", 16)` secret in combat under restrictions? Ruling J makes "Pummeler equipped" follow the Swap button when it is | needs the live client | owner in-game test (docs/testing.md) | OPEN |
| A swap that fails in combat leaves the Swap toggle inverted until the next out-of-combat sync | the restricted snippet cannot see equipment | owner in-game test; revisit if it happens in practice | OPEN |
| Use countdown starts even when the use itself fails (cooldown, GCD) | needs the live client to see how often | owner in-game test | OPEN |
| `/click MCPPalSwap` twice goes to the Pummeler and back; `/click MCPPalUse` starts the countdown | proven against Blizzard source only | owner in-game test | OPEN |
| Drag: combat starting mid-drag (OnDragStop has no combat guard) | needs the live client | owner in-game test | OPEN |
| Settings labels (weapons hint, macros line) may clip; empty slot has no dashed border | looks | owner in-game test | OPEN |
| Pips are squares and the unlock outline is solid (mock-up: circles, dashed) | looks; accepted for 1.0 | owner asks after seeing it | OPEN |
| Main branch protection may block the bot's CHANGELOG push in publish.yml | repo setting | before the first release tag | OPEN |
| Test-only gaps: `_G` reuse path, HookScript chaining in the stub, secret bag ID / GetItemCount, widget specs, check_package.sh test, changelog-insert snippet test | no user impact | next change in that area | OPEN |
| Minor code polish: dead `ns.Frame` guard, border texcoords divide by literal 4, `db.point` unvalidated, slider OnShow rewrites `db.scale`, edit box keeps text on Escape, `/mcppal` in combat may be blocked, renderer takes the first SVG path only, committed art not pixel-compared | no user impact found | next change in that area | OPEN |
