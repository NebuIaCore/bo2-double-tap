# BO2 Double Tap

Double Tap in Black Ops 7 Zombies works as in Black Ops 2, for [Kronos](https://github.com/Divity/kronos-data).

![Double Tap machine](preview.png)

| | Black Ops 7 | With this mod |
|---|---|---|
| Fire rate | a quarter faster | a third faster |
| Each bullet that hits | normal damage | twice the damage, on every shotgun pellet too |
| What you see | one bullet | a second bullet beside the first |
| Rockets, grenades, knives, scorestreaks | normal | normal |

- The perk's own augments keep working on top.
- With classic points the second bullet pays its own 10.
- Shotguns get the damage but no second set of pellets to see. Guns that burn or stun show no second hit on zombies.
- If FuzMenu's own "Double Tap 2.0" is on, this mod steps back, so the damage is never doubled twice.

## Install

From the Workshop page in the Kronos launcher. By hand: put `mod.json` and the `scripts` folder into `cod25/kronos/mods/bo2_double_tap/`.

The fire rate and how far the second bullet strays are set at the top of `scripts/zm_bo2_double_tap.gsc`.
