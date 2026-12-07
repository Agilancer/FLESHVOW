# GRAVEWELL

A grimdark vertical boomer shooter built in Godot 4.7. Fight down through a charnel house, then through a rotting fen, a rendering foundry and a frozen belfry. At the bottom, the Gravehart Hydra waits in the Maw.

**Play in your browser:** https://agilancer.github.io/FLESHVOW/

Click the game to capture the mouse. Esc releases it. The first load is about 95 MB.

## Controls

| Key | Action |
| --- | --- |
| WASD | Move |
| Space | Jump (press again in the air to double-jump) |
| Shift | Dash (2 charges) |
| E / Middle mouse | Meat hook |
| F | Kick |
| Left / Right mouse | Fire / alt-fire |
| 1-7, mouse wheel, Q | Weapons |
| R | Respawn after death |

## What's in it

- **Seven guns**, each with an alternate fire: Gristle Chewer, Charnel Scattergun, Meat Grinder, Impaler, Bile Mortar, Skullcaster and Exsanguinator.
- **Dismemberment.** Limbs and heads come off, and crawlers keep coming. Gibs, blood decals and stumps that keep spurting.
- **Kill combos** (Double Kill to Gore God) with hitstop on gibs. Kills drop blood motes that home in on you and heal you.
- **Five zones** stacked vertically and joined by launch pads, chains and the hook. Each zone has its own fog, light, music and ambient particles.
- **A boss with three heads and a heart.** Sever the heads before they regrow, then destroy the heart.

## Building

The Godot project lives in [`godot/`](godot/). Open it in Godot 4.7.2 to play or edit. Everything is built in code from `scripts/level.gd`.

To rebuild the web version at the repo root (this needs the 4.7.2 export templates):

```
godot --headless --path godot --export-release "Web" ../index.html
```

Test hooks (pass them after `--`):

- `--playtest` runs an automated full run.
- `--shots <dir>` saves a rendered screenshot tour.

## Credits

- Guns: vectorclad.
- Textures, monsters, skulls, sound and music: the bm asset repo.
- Font: [IM Fell English](https://iginomarini.com/fell/) by Igino Marini, SIL Open Font License (`godot/assets/fonts/IM_FELL_LICENSE.txt`).
