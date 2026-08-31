# CETMonkey

A toolbox window for Cyber Engine Tweaks: a library of diagnostic scripts you
can run with a click or a hotkey, a crosshair for aiming at props, and a
teleport list.

Built for people who make mods, or who are trying to work out why one is not
behaving.

## Why it exists

**The CET console eats multi-line pastes.** It strips newlines, silently
concatenating your statements into a syntax error. Anything longer than one line
has to be read from a file — so CETMonkey reads scripts from a folder, runs them
properly, and writes what they found to `output.txt`.

Every script also gets a **real hotkey**, registered under CET's Bindings tab, so
the ones you use constantly do not need the overlay open at all.

## The library

| Script | What it tells you |
|---|---|
| **Identify what is under the crosshair** | Class, entity ID, device state, TweakDB record, vendor ID. The one you will use most |
| **Seal or unseal the door you are looking at** | Toggles a door's sealed state, which persists in the save |
| **Log where you are aiming** | Appends positions to `log.txt` — fire at each prop in turn and match them up offline |
| **Dump the player inventory** | Every carried item with its record path, and whether that record still resolves |
| **Dump a vendor's stock** | Everything a vendor lists, with quality and the price records behind it |
| **Explain an item's price** | Breaks `buyPrice` into its `Price.*` records, and lists anything pre-installed |
| **Balance snapshot** | Eddies, attributes, perk points, materials, gear tiers — things saves do not expose |
| **List active status effects** | Every effect on the player, including ones with no UI and no stats row |
| **Compare arm cyberware variants** | Physical vs Chemical/Electric/Thermal at one quality tier, side by side |

Scripts are plain files in `scripts\`. Drop your own in, hit **rescan**, and it
appears — the first two comment lines become its title and description, so the
library reads like documentation with no separate manifest to maintain.

One catch: **a new script needs a mod reload before its hotkey exists.** CET only
accepts `registerHotkey` while a mod is loading, so there is no way to add one
later.

## Ticks are bookmarks, not switches

The checkbox beside each script **marks** it. It does not disable anything —
every script stays runnable and keeps its hotkey whether it is ticked or not.
Tick the few you use, then turn on **show only checked** to filter a long library
down to them.

It was called "show enabled only" until somebody reasonably assumed unticking a
script turned it off. It never did.

## Crosshair

A click-through centre-screen crosshair that draws with the overlay closed and
never takes input from the game. For aiming at a prop without leaving the game's
own crosshair on.

## Teleport

Filter and jump to saved locations, and record new ones where you stand.

`locations.lua` **ships empty**, because a location list is personal — it records
where you have been and what you called it. Fill it from AMM's
`User\Locations` folder, or write rows by hand:

```lua
return {
  { name = "Afterlife", x = -1470.5, y = 1420.9, z = 15.2, w = 1, yaw = 90 },
}
```

**Record here** writes a single location in AMM's own JSON format, ready to drop
into AMM's folder.

## Install

Requires [Cyber Engine Tweaks](https://www.nexusmods.com/cyberpunk2077/mods/107).

Install with Vortex or MO2, or unzip into the game folder. It lands at
`bin\x64\plugins\cyber_engine_tweaks\mods\cetmonkey\`.

Open the CET overlay and find the **CETMonkey** window.

## Files it writes

All inside its own folder, all safe to delete:

| | |
|---|---|
| `output.txt` | the last script's output — **overwritten every run** |
| `log.txt` | appended to, never truncated, by scripts that build a list |
| `config.lua` | which scripts you have ticked, and the filter state |

## Building

```powershell
.\tools\New-ModPackage.ps1 -Version 3.0.0
```

Writes `build\CETMonkey-<version>.zip` with `bin\` at the root, which is what a
mod manager needs. It refuses to build if the fallback manifest has drifted from
the files beside it, if runtime output would ship, or if `locations.lua` has
anything in it.

Pushing a `v3.0.0` tag runs the same script in CI and attaches the zip to a
GitHub release.

## Licence

MIT. See `LICENSE`.
