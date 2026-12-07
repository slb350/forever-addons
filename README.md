# Forever AddOns

Standalone addons for **World of Warcraft: Forever** (`1.60.1`, Interface `16001`). Each addon lives in its own top-level folder.

## Addons

- **`BreathAlert`** — Flashes a giant red countdown banner with a submarine klaxon when underwater breath drops below 10 seconds, and flashes an orange banner with a voice warning when a water breathing buff (Water Breathing, Unending Breath, or elixirs) has 10 seconds left. Options live under **Options > AddOns > BreathAlert**; `/ba test` previews low breath and `/ba testbuff` previews the expiring buff warning.
- **`DungeonReady`** — Out-of-combat Forever pre-pull party/raid buff checker (Mark of the Wild, Fortitude, Arcane Intellect, Divine Spirit, Thorns on tank, Soulstone, Paladin Blessings), loud low-durability warning banner on dungeon entry or ready check, and a rolling 5-instances-per-hour lockout tracker across characters. Options live under **Options > AddOns > DungeonReady**; `/dr` toggles the panel, `/dr lockouts` prints recent lockouts, and `/dr testdur` previews the durability warning.
- **`EliteAlert`** — Displays a giant golden winged skull overlay at 80% opacity across the screen whenever you target an attackable Elite, Rare Elite, or Boss creature in the open world, and automatically disables itself inside dungeons and raids. Options live under **Options > AddOns > EliteAlert**; `/ea test` and `/ea boss` preview the overlay.
- **`EnergyTick`** — Secret-safe 2-second Energy tick spark bar for Feral Cat Druids and Rogues with an optional powershift wait-zone highlight, countdown timer, and a Druid mana bar shown while in any shapeshift form. Options live under **Options > AddOns > EnergyTick**; `/et test` previews the bars, `/et lock` toggles dragging, and `/et reset` resets position.
- **`HealerAlert`** — Automatically warns `/p` (`Healer warning, under 20% mana. Low mana.`) when healer mana drops below 20% (with recovery hysteresis and cooldown), shows a personal pulsing icon (never party chat) when a Paladin tank lacks Righteous Fury, inspects Paladin tanks for Holy Shield talent and tracks Holy Shield usage across fights via combat events and post-combat `C_DamageMeter`, and tracks Warrior Shield Block usage when combat data is readable. Options live under **Options > AddOns > HealerAlert**; `/ha status`, `/ha test`, and `/ha tank <name>` inspect, preview, or assign tanks.
- **`LizQuest`** — Replaces Blizzard's default quest tracker with a movable, collapsible overlay that shows only quests active in your current zone or dungeon (including cross-zone objectives, Vanilla dungeon quests, and live countdown timers for timed quests) and untracks the rest in your Quest Log. Right-click quests to pin across zones, super-track, share, or abandon; options live under **Options > AddOns > LizQuest** (`/lq`).
- **`LockUtility`** — Warlock summon queue (watches party/raid/whisper chat for `123`/`summon` and lists out-of-zone group members with one-click Ritual of Summoning + chat announce), Forever rank-accurate Soulstone & Healthstone tracker with one-click create/use buttons, and low Soul Shard alert. Options live under **Options > AddOns > LockUtility**; `/lu toggle`, `/lu clear`, and `/lu test` control or preview the panel.
- **`PetAlert`** — Flashes a pulsing warning banner with repeating sound when your pet dies (`PET DEAD!`), disappears (`NO PET!`), or sits on Passive (`PET PASSIVE!`) during combat, while respecting Warlock Demonic Sacrifice buffs and dismount grace periods. Options live under **Options > AddOns > PetAlert**; `/pa test`, `/pa missing`, and `/pa passive` preview each mode.
- **`PvPFlagAlert`** — Displays giant crossed swords at 80% opacity across the screen with a live countdown timer for the first 10 seconds and last 10 seconds of your PvP flag (or for 10 seconds when permanently flagged), and shows the crossed swords without a countdown when targeting a PvP-flagged player or NPC. Options live under **Options > AddOns > PvPFlagAlert**; `/pvpflag test` (or `/pfa test`) previews the overlay for 15 seconds.
- **`Upgrade`** (`Upgrade?`) — Scores hovered items against your equipped gear, bags, saved off-spec snapshots, or Blizzard Equipment Manager sets using WoW Forever stat weights matched to your active talents (all 9 classes, 28 specs including Feral Cat vs. Bear, unified Hit/Crit, Expertise, and Healing-to-Spell-Power overlap, plus Leveling vs. Level 60 Raid scaling and cap tapering). Includes a movable quick-menu pill (left-click to pick spec and comparison set or save your current gear as an off-spec set; right-click to quick-toggle between Auto and your off-spec), Shift-hover stat deltas, **Options > AddOns > Upgrade?**, and `/upg menu`, `/upg status`, `/upg spec <auto|name>`, `/upg save [spec]`, `/upg weights`, and `/upg test`.

## Installing an addon

Download the latest zip from [GitHub Releases](https://github.com/slb350/forever-addons/releases/latest) and extract it directly into your WoW Forever `AddOns` directory:

- **macOS:** `/Applications/World of Warcraft/_forever_/Interface/AddOns/`
- **Windows:** `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`

Or symlink directly from a local checkout on macOS:

```sh
ln -s "$PWD/<AddonName>" "/Applications/World of Warcraft/_forever_/Interface/AddOns/<AddonName>"
```

Restart the game after adding a new addon folder. After that, `/reload` picks up edits to existing files.

## Releases

A `post-commit` hook (`.githooks/post-commit`) runs `scripts/release.sh` after every commit to zip each addon (excluding `tests/` and `.luacheckrc`) and update the rolling `latest` GitHub release.

- Enable the hook in a fresh clone: `git config core.hooksPath .githooks`
- Build zips locally without uploading: `./scripts/release.sh --local`
- Skip the release hook for one commit: `SKIP_RELEASE=1 git commit ...`

## Developing

WoW Forever runs Vanilla content on the Retail (12.1) client engine, so addons target Interface `16001` and use Retail UI APIs (`Settings`, `MenuUtil`, `ScrollBox`, `C_CVar`, `C_EditMode`) while respecting 12.x restrictions (no `COMBAT_LOG_EVENT_UNFILTERED`, opaque secret values in restricted contexts).

Tools used in this repo:
- `luacheck` — Lua 5.1 linting
- `luajit` — unit tests against a mock WoW API
- `stylua` — Lua formatting
