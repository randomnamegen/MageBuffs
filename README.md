# MageBuffs

A small window for WoW Forever that shows who in your group is missing Arcane Intellect, Dampen/Amplify Magic, and keeps track of your own Mage/Ice Armor.

MageBuffs is a fork of [Magely Forever](https://github.com/Spotnick2/Magely) v1.3.0 by Spotnick, used under the
MIT license.

## Buffs
- **Arcane Intellect and Arcane Brilliance** for your group or raid.
- **Ice Armor or Mage Armor** on yourself. Frost Armor will be cast until you learn Ice Armor.
- **Amplify Magic or Dampen Magic** on everyone, one at a time.

## Clicks
- **Left click a row**: Arcane Brilliance once you know it, otherwise Arcane Intellect on whoever needs it.
- **Right click a row**: always the single buff.
- **Hover a row** to see each person, and click a name to buff them.
- **The buttons under the rows** toggle between Amplify Magic or Dampen Magic and Ice Armor or Mage Armor. Also can be turned off.

The game allows one cast per click, and the window can't change its buttons during a fight.

## How it picks somebody
- It buffs whoever is missing the buff, then whoever is running low. You set how many minutes count as low in /mb config.
- If the only person missing it is out of range, the click won't waste mana on somebody who doesn't need it.
- Somebody with a lower rank than yours counts as missing it, unless they're too low-level for a better one.
- Low-level players get the highest rank they can take.
- Arcane Intellect skips the classes you choose. Warriors and Rogues are skipped by default.

## Options
`/mb config`, or Options > AddOns > MageBuffs. Settings are saved per character.
- Turn off Arcane Brilliance and buff one person at a time.
- Buy 20 Arcane Powder when you're out and open a vendor who sells it. On by default.
- Hide the window in combat, show it while solo, or lock it in place.
- Various skins to choose from.

## Commands
- `/mb`: show or hide the window
- `/mb amplify`, `dampen`, `ice`, `mage`: turn that buff on or off
- `/mb skin`: next skin
- `/mb config`: options
- `/mb reset`: move the window back to the middle

## What's different from Magely
- Adds Ice Armor and Mage Armor, on/off buttons under the rows, a rebuff time for each buff, classes to skip,
  lower-rank checks, hiding in combat, and its own skins.
- Changes how a click picks its target, so it doesn't waste mana when the person who needs it is out of range.
- Drops pets, the per-instance and "when detected" modes, and the member count for Brilliance.

## For developers
- `Libs/MageBuffsEngine` is Spotnick's LibGroupBuffs r49 under its own name, so other addons' copies never
  replace it. Changes from r49 are marked `MageBuffs:`.
- `Family/` is from Magely. Comments there and in `Libs/` that name other addons or issue numbers are upstream's.
- `Family/Instances.lua` and the advice in `Family/Mage.lua` are kept for a later feature; nothing shows them yet.
- Tests: `cd tests && luajit test_magebuffs.lua`
