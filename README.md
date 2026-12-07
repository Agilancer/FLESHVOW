# FLESHVOW

A grimdark vertical boomer shooter built in Godot 4.7. Fight down through a charnel house, then through a rotting fen, a rendering foundry and a frozen belfry. At the bottom, the Gravehart Hydra waits in the Maw.

**Play in your browser:** https://agilancer.github.io/FLESHVOW/

It runs on desktop and on phones and tablets. The first load is about 95 MB.

- **Desktop:** pick a mode on the title screen, then click once more to take the mouse. Esc pauses.
- **Phones and tablets:** hold the device sideways. On-screen controls appear as soon as you touch the screen.

## Controls

| Keyboard and mouse | Touch | Action |
| --- | --- | --- |
| WASD | Left thumbstick | Move |
| Mouse | Drag on the right half (also while holding FIRE) | Look |
| Left / right mouse | FIRE / ALT | Fire / alt-fire |
| Space | JUMP | Jump (press again in the air to double-jump) |
| Shift | DASH | Dash (2 charges) |
| E / middle mouse | HOOK | Meat hook |
| F | KICK | Kick |
| 1-7, mouse wheel, Q | GUN | Weapons |
| Esc | II | Pause |
| R / T | RISE AGAIN / TITLE | After death: respawn / back to the title screen |

## What's in it

- **Seven guns**, each with an alternate fire: Gristle Chewer, Charnel Scattergun, Meat Grinder, Impaler, Bile Mortar, Skullcaster and Exsanguinator.
- **Two modes.** The campaign, and The Endless Horde: wave survival in the ossuary hall.
- **Dismemberment.** Heads and limbs come off, and crawlers keep coming. Explosives and point-blank blasts tear bodies apart.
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
- `--shots <dir>` saves a rendered screenshot tour. Add `--title`, `--horde`, `--flash` or `--touch` for the other tours.

## Credits

- Guns: vectorclad.
- Textures, monsters, skulls, footsteps, gore sounds and music: the bm asset repo.
- Font: [IM Fell English](https://iginomarini.com/fell/) by Igino Marini, SIL Open Font License (`godot/assets/fonts/IM_FELL_LICENSE.txt`).
- Sound effects in `godot/assets/sfx/` (all CC0 / public domain, cut and mixed for the game):
  - [The Free Firearm Sound Library](https://opengameart.org/content/the-free-firearm-sound-library): recorded by Ben Jaszczak, Brian Nelson, Kevin Heras and Matthew Nanney.
  - [Kenney](https://kenney.nl) Impact, Sci-fi, Interface and RPG audio packs.
  - OpenGameArt CC0 packs by rubberduck (creatures, bangs, breaking and hits, sci-fi), artisticdude (zombies), saturn91, Darsycho (zombie moans and monster snarls), pauliuw (monsters and beasts), trazzz123 (deep monster roar), springyspringo (gun reloads), EZduzziteh (explosions), Almitory (air whoosh), bart (heartbeats), Paul Wortmann (dark cavern ambience) and the 150 Combat SFX compilation.
  - Bell: "Peace bell, Hiroshima" by Heigh-hoo, Wikimedia Commons (CC0).
