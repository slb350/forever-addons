# Forever AddOns

Standalone addons for **World of Warcraft: Forever** (`1.60.1`, Interface `16001`). Each addon lives in its own top-level folder.

## Addons

- **`BreathAlert`** — Flashes a giant red countdown banner with a submarine klaxon when underwater breath drops below 10 seconds, and flashes an orange banner with a voice warning when a water breathing buff (Water Breathing, Unending Breath, or elixirs) has 10 seconds left. Options live under **Options > AddOns > BreathAlert**; `/ba test` previews low breath and `/ba testbuff` previews the expiring buff warning.
- **`EliteAlert`** — Displays a giant golden winged skull overlay at 80% opacity across the screen whenever you target an attackable Elite, Rare Elite, or Boss creature in the open world, and automatically disables itself inside dungeons and raids. Options live under **Options > AddOns > EliteAlert**; `/ea test` and `/ea boss` preview the overlay.
- **`LizQuest`** — Replaces Blizzard's default quest tracker with a movable, collapsible overlay that shows only quests active in your current zone or dungeon (including cross-zone objectives, Vanilla dungeon quests, and live countdown timers for timed quests) and untracks the rest in your Quest Log. Right-click quests to pin across zones, super-track, share, or abandon; options live under **Options > AddOns > LizQuest** (`/lq`).
- **`PvPFlagAlert`** — Displays giant crossed swords at 80% opacity across the screen with a live countdown timer for the first 10 seconds and last 10 seconds of your PvP flag (or for 10 seconds when permanently flagged), and shows the crossed swords without a countdown when targeting a PvP-flagged player or NPC. Options live under **Options > AddOns > PvPFlagAlert**; `/pvpflag test` (or `/pfa test`) previews the overlay for 15 seconds.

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

A `post-commit` hook (`.githooks/post-commit`) runs `scripts/release.sh` after every commit to zip each addon (excluding `tests/` and `.luacheckrc`), tag a new release (`vYYYY.MM.DD.N`), push to GitHub, and publish a new GitHub Release marked as Latest.

- Enable the hook in a fresh clone: `git config core.hooksPath .githooks`
- Cut a new GitHub release manually: `./scripts/release.sh` (or `./scripts/release.sh v1.2.3`)
- Build zips locally without uploading: `./scripts/release.sh --local`
- Skip the release hook for one commit: `SKIP_RELEASE=1 git commit ...`

## Developing

WoW Forever runs Vanilla content on the Retail (12.1) client engine, so addons target Interface `16001` and use Retail UI APIs (`Settings`, `MenuUtil`, `ScrollBox`, `C_CVar`, `C_EditMode`) while respecting 12.x restrictions (no `COMBAT_LOG_EVENT_UNFILTERED`, opaque secret values in restricted contexts).

Tools used in this repo:
- `luacheck` — Lua 5.1 linting
- `luajit` — unit tests against a mock WoW API
- `stylua` — Lua formatting
