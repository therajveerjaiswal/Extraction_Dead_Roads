# Extraction: Dead Roads (Godot 3.5)

## Windows (64-bit)
- **PLAY.bat**: downloads Godot 3.6.3 on the first run, opens the editor to import
  the files (close it when the progress bars finish), then starts the game.
- **BUILD_EXE.bat**: makes `build/ExtractionDeadRoads.exe`, which runs on its own.

Both need internet the first time. The map is generated when the game starts.

If something goes wrong, the log is in
`%APPDATA%\Godot\app_userdata\Extraction Dead Roads\logs\godot.log`.

## Goal
Survive two days. Weapons and ammo lie inside houses; crates hold crafting supplies.
On Day 3 a red flare marks the extraction (09:00 to 18:30). It is ringed by blocks
and guarded: go in on foot and hold the zone for 30 seconds.
A full day and night lasts 10 minutes (`DAY_LENGTH` in `scene/game/game.gd`).

Zombies hunt by sound: footsteps 4 m, running car 10 m, gunshots 30 m.

## Controls
WASD move, Shift sprint, Space jump, mouse fire/aim, R reload, G drop,
1-4 / wheel switch weapons, E pick up or open crate, F vehicle, V refuel,
Tab/I backpack and crafting, N night goggles, M map, T skip an hour,
H help, Esc pause. Keys can be changed under Options.

## Tuning
| What | Where |
|---|---|
| Roads, buildings, extraction sites | top of `scene/game/world.gd` |
| Zombie health/speed | `MODELS` in `zombie.gd`; numbers on the map in `manage_zombies()` |
| Vehicle speed, tank, fuel use | `TYPES` in `vehicle.gd` |
| Recipes | `RECIPES` in `scene/singletons/Inv.gd` |
| Crate supplies | `LOOT` in `crate.gd` |
| Weapons and ammo in houses | `spawn_house_loot()` in `game.gd` |
| Hearing ranges, strength per day | top of `zombie.gd` |
| Vehicle durability | `DURABILITY` in `vehicle.gd` |

## Sounds
All sounds are synthesised placeholders (the asset pack has no audio). To use real
recordings, replace the files in `assets/sounds/` keeping the same names.
