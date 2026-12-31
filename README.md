# New Year Convoy

**The Forever Winter · UE4SS 4.x · Windows · v0.1.0**

[**Download v0.1.0**](dist/TFW_NewYearConvoy_0.1.0.zip?raw=true) · [Русская инструкция](README_RU.txt) · [Installation](#installation) · [Commands](#commands)

| Euruska T-90 · Northern Star | Europa Merkava · Silent Night |
| --- | --- |
| ![T-90 with blue lights, an ice staff and presents](artwork/T90_Euruska.png) | ![Merkava with a wreath, bells and warm lights](artwork/Merkava_Europa.png) |
| Ded Moroz rides with a snowflake staff, blue lights and a star on the bow. | Santa brings a candy cane, brass bells, a wreath and warm multicoloured lights. |
| ![Ded Moroz at the turret](artwork/T90_Mascot.png) | ![Santa next to the parcels](artwork/Merkava_Mascot.png) |

*Blender previews. In game, tanks retain their original armour and camouflage. Lighting depends on the map and available materials.*

Charred parcels, torn tinsel and strings of lights with burnt-out bulbs dress up the two tanks already in the game. Decorations follow the hull, turret and gun. They have no collision and are removed from wrecks. The mod adds no keybinds, vehicles or gameplay changes.

## Installation

1. Close the game. Set up [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) 4.x for The Forever Winter.
2. Copy the **TFWNYConvoy** folder into your active UE4SS **Mods** directory. A typical location is `The Forever Winter\Windows\ForeverWinter\Binaries\Win64\Mods\`. Some installations use `Win64\ue4ss\Mods\`.
3. Check that `Mods\TFWNYConvoy\Scripts\main.lua` exists. Keep both PAK files in `Mods\TFWNYConvoy\Paks\`. Lua reads these data files directly. Moving them to Content will break the mod.
4. The empty `enabled.txt` is intentional. If you manage mods with `mods.txt`, add `TFWNYConvoy : 1` once. Preserve all existing entries.
5. Start a single-player raid and find an intact T-90 or Merkava. Assembly takes a few seconds per vehicle. No spawner is required.

To uninstall, close the game, remove the TFWNYConvoy folder and remove its line from mods.txt if you added one.

## Commands

Use the UE4SS console if available. Results appear in UE4SS.log under `[TFW-NY]`.

| Command | Action |
| --- | --- |
| `nyc_status` | Report decorated tanks, wrecks and the queue |
| `nyc_off` / `nyc_on` | Remove or restore decorations for this session |
| `nyc_retry` | Scan again after an error |
| `nyc_debug` | Toggle detailed logging |

To disable one design, set `T90=false` or `Merkava=false` in CONFIG at the top of Scripts/main.lua. The default `glow=1.0` controls working LEDs. Restart after editing.

## Compatibility

Tested in single player. Multiplayer and third-party vehicle replacements are unverified. If a lamp shader is unavailable the mod uses coloured lenses. Some bulbs are deliberately black. If nothing appears, look for `PAK_OK`, `READY` and `ATTACHED`. Restore missing or modified files after `PAK_SKIP`.

## Project files

Only TFWNYConvoy is needed to play. The source folder contains editable decoration meshes and reference material maps. The artwork folder contains eight studio previews. Run `lua tests/convoy.lua` from the repository root with Lua 5.4 to check the packaged meshes against mock game objects. See [source notes](source/README.md).

Created with generative AI assistance for code, modelling scripts and documentation. The Forever Winter and its game assets belong to their respective owners. This is an unofficial fan mod.
