# FRLG Modern Move Animations

For gen1recomp, FireRed / LeafGreen. Built to sit alongside 1025Dex.

1025Dex adds the post-Gen-3 moves, but the engine has no animations for them, so
they all play the generic hit. This mod gives 450 of 1025Dex's 478 post-Gen-3
moves their real animations.

## How it works
- The animation scripts are pokeemerald-expansion's own
  (`data/battle_anim_scripts.s`), converted offline into the same op tables the
  engine's ROM extractor produces, and played by the engine's own animation VM.
- Moves are matched to Expansion's scripts **by name**: 1025Dex and Expansion
  number moves differently from #659 on.
- `tags/` + `tags_meta.lua`: sprite sheets FireRed doesn't have, rebuilt from
  Expansion's `graphics/battle_anims` PNGs in the engine's tag format.
- `extras.lua`: Lua ports of Expansion sprite callbacks / visual tasks the
  engine has no port for, written against the engine's pret-emulation layer.
- Backgrounds Expansion added (e.g. BG_FIRE) are swapped for the closest
  FireRed background.
- Only touches moves numbered above 354, so FireRed's own animations are
  unchanged. If 1025Dex isn't installed, the mod does nothing.

## Still on the generic hit (28)
Moves whose animation needs effects with no port yet, including Brine, Heart
Swap, Hex, Phantom Force, Dark Void, Bestow, Volt Switch, Techno Blast, Ion
Deluge, Topsy-Turvy, Core Enforcer, Mind Blown, Snipe Shot, Dragon Darts,
Breaking Swipe, Meteor Assault, Steel Beam, Steel Roller, Shell Side Arm,
Terrain Pulse, Poltergeist, Wicked Blow, Glacial Lance, Shelter, Syrup Bomb,
Ivy Cudgel and Tera Starstorm.

## Testing
Every included script was run headless through the engine's animation VM
(gen1recomp 0.4.8) and finishes without errors or stalls, and the mod has been played in-game.

## Install / uninstall
Drop the `frlg_move_anims` folder into `mods/`. Delete it to uninstall.

## Credits
Animation scripts, sprite templates and graphics: the pokeemerald-expansion
team (rh-hideout/pokeemerald-expansion) and everyone in its CREDITS.md.
