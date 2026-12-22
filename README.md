# SCP: Lost Control (modified version)

A modified version of [SCP: Lost Control](https://github.com/danx91/SCP-LC), a Garry's Mod gamemode set in the SCP universe.

**The original gamemode was created by [danx91](https://github.com/danx91). This is not my gamemode.** This repository contains my changes to it, made for a private server. It is based on the original version **Beta 0.11.1 rev. 2** (November 2025).

## What I changed

### New playable SCPs
Each one has its own abilities and upgrade tree.

- **SCP-IMP**: claws, fireballs, leap and dash, wall climbing
- **SCP-PINKY**: gore attack, a charge that can break doors, armor, rage mode
- **SCP-YETI**: melee attacks, snowballs that slow players down, corpse infection

### SCP-049 zombies
- New zombie abilities: leap and rock throwing
- Each zombie type now has its own model
- Limits now count the zombies of each type that are alive, instead of a fixed supply
- Zombie stats rebalanced

### New factions
- **Serpent's Hand**: allies of the SCPs, with an undercover agent and soldier, medic, heavy and commander classes
- **DOOM**: a support team that can appear once per round, with two classes, Doomguy and Doom Slayer

### New classes
- **Class D**: hidden weapon, disguised as a scientist, cannibal
- **Scientists**: medic, special scientist, administrator
- **MTF and guards**: NTF private, NTF heavy
- **GOC**: undercover agent, sniper, heavy

### New items and mechanics
- **Capture system**: MTF and guards can capture Class D, and Chaos Insurgency can capture scientists. Includes capture zones, HUD markers, XP and points
- **Fuse repair kit** and temporary fuses for fuse boxes
- **Corpse eating** for the cannibal class
- **Special scientist device** with one of three abilities: ally speed boost, SCP slowdown or spy detection
- **SCP selector**: a menu for changing your SCP before the round starts
- Proximity voice chat between SCPs and Serpent's Hand
- New vests, weapon loadouts and access chips
- Adrenaline, morphine and documents, which the original removed in 0.11.1, are kept

### Administration
- New ULX commands for spawning items, vests, fuses, weapons and entities
- Commands for premium status, prestige points and custom scoreboard badges
- Admin room teleport

### Map and localization
- New spawn points, capture zones and faction positions for `gm_site19`
- Russian and English text for all the new content

## Installation

1. Clone or download this repository into `garrysmod/addons/`.
2. Install the content from the original [Steam Workshop collection](https://steamcommunity.com/workshop/filedetails/?id=1805981251).
3. Select the **SCP: Lost Control** gamemode and start the server.

Extra models, sounds and weapons used by the new classes are not included in this repository.

## Credits

- **Original gamemode:** [danx91](https://github.com/danx91) · [GitHub](https://github.com/danx91/SCP-LC) · [Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2402059605)
- **Modifications:** [Ngraan](https://github.com/Ngraan)

Please report problems with this version here, not to the original author.

## License

The original gamemode is released under the [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/) license. This modified version is distributed under the same license.
