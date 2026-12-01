# Kraken Buff Acknowledgement

Kraken's buff responder for World of Warcraft: Forever. When another player buffs
you, it:

1. **Whispers them an in-character thank-you**, automatically, after a short
   "typing" delay. The line is drawn for your character's race, class and faction,
   the buff you received, and whether you've traded buffs with them before.
2. **Offers to buff them back.** A button appears with your best buff for them
   (Fortitude, Mark of the Wild, Arcane Intellect, a Blessing...). One click, or one
   key, targets them, casts it and hands your own target back. Once the buff is
   seen to reach them, they get a whisper describing what you gave: "I have placed
   upon thee the Mark of the Wild, Prime, and nature's protection with it, for a
   while."

About 270 whisper lines and 1,080 buff-back lines, covering every Forever race
(including the Skyborne) and class. Most of the lines, and the way the button
works on Forever, come from [Manners](https://github.com/fpsacha/Manners) by Sacha
(MIT, see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)).

Current version: **2.5.1**. The included manifests target the official World of Warcraft: Forever launch client (build **1.60.1.70790**, product `wowf`), interface
**16001** (`camelot`). Compatibility with other clients/builds is unverified.
Restricted or unresolved caster identity can prevent a reply; diagnostic API
attempts/outgoing echoes do not prove that the recipient received a whisper.

## Installation

Download the repository ZIP, extract it, and rename the extracted addon folder
to **KrakenBuffAcknowledgement**. Put it in the intended client's
`Interface/AddOns` directory. The folder must directly contain
`KrakenBuffAcknowledgement.toc` and the Lua files, without an extra nested folder.
Enable the addon in WoW and restart the client if it was newly installed.

## Using it

- `/kba` or `/buffr` — command help.
- `/kba options` — timing and cooldown settings.
- `/kba status` — current configuration.
- `/kba on` / `/kba off` — enable or disable responses.
- `/kba typing fixed` / `/kba typing random` — typing-delay mode.
- `/kba delay 10` — fixed delay in seconds.
- `/kba range 8 14` — random typing-delay range.
- `/kba gap 3` — minimum gap between replies.
- `/kba cooldown 60` — same-player cooldown.
- `/kba excludegroup on` / `/kba excludeguild on` — exclude those players.
- `/kba plates on` / `/kba plates off` — friendly-nameplate assistance.
- `/kba diagnose` — copyable diagnostic snapshot.
- `/kba return on` / `/kba return off` — the buff-back button.
- `/kba return whisper` / `say` / `quiet` — after returning a buff, whisper them
  what you gave (the default), say a line in /say as you cast, or say nothing.
- `/kba return time 120` — how long the button waits (30–600 seconds).
- `/kba button unlock` / `lock` / `reset` — move the button (drag it while
  unlocked), or put it back below the centre of the screen.
- `/kba button test` — put your buff for your current target on the button.

## The buff-back button

Blizzard doesn't let addons cast spells by themselves, so returning a buff always
takes one click or key press. Bind a key under **Options > Keybindings > Kraken Buff
Acknowledgement**. Right-click the button to skip someone. If several people buffed
you, they queue up behind each other.

- **Which buff:** your best buff they can use. Priests give Fortitude (Divine Spirit
  if they gave you Fortitude), druids Mark of the Wild, mages Arcane Intellect (not
  to warriors or rogues), paladins Kings, else Wisdom (Might only to a known
  melee class). The same buff is never sent back to whoever gave it.
- **The whisper:** sent only once the buff is known to have reached them, after the
  thank-you if that's still being typed:
  - **Confirmed** when the game names them as the cast's target, or their buffs
    show it.
  - **Probably** when they were visible, online, alive and in range as you pressed,
    but the game says nothing more. This is still whispered.
  - **Not whispered** otherwise ("Cast Fortitude, but couldn't confirm it reached
    Prime").
- **When it goes wrong:** if they've gone, `/target` finds nobody and the game casts
  at whoever you had targeted (or at you). KBA says so ("Your Fortitude went to
  Tess, not Prime") and offers them again. A cast that fails, or a buff that never
  shows up on them, is offered again too, up to 3 times; right-click to give up.
- **`/kba return say`** puts a /say line in the macro instead, said as you cast and
  only when they're visible and in range.
- **Combat:** the game locks secure buttons during combat. The button keeps what it
  had when the fight began and updates as soon as the fight ends.
- **Hunters, rogues, warriors, shamans and warlocks** have no buff to give a
  stranger, so they get the whisper only.

The default fixed delay is 10 seconds, random range is 8–14 seconds, reply gap
is 3 seconds, and same-player cooldown is 60 seconds. Friendly-nameplate
assistance is enabled by default. `/kba test` sends a test whisper to another
targeted player; use it only when you intend to send that message.

Settings are stored locally in `DB_BuffResponder` through WoW SavedVariables.
Personal settings, account folders and live diagnostic exports are not included
in this repository. Exit WoW before copying SavedVariables to another client.

## Lines

`Lines.lua` is generated: `tools/extract_manners.py` reads Manners' `Phrases.lua`
and `tools/gen_lines.py` keeps Forever's peoples, classes and buffs, adds KBA's own
lines, and splits them. The whisper goes out before (and whether or not) you
return the buff, so lines that say or imply giving something back ("Here's
yours!") are kept for the buff-back button only.

## Validation and maintenance

`tests/kba_harness.py` replays the addon against a mock client
([lupa](https://pypi.org/project/lupa/)): `python -I tests/kba_harness.py .`

See [CHANGELOG.md](CHANGELOG.md), [LIVE-TEST.md](LIVE-TEST.md),
[LIVE-INVESTIGATION.md](LIVE-INVESTIGATION.md), and
[TEST-RESULTS.md](TEST-RESULTS.md) for existing maintenance notes. Some refer
to earlier versions and historical tests; they are not fresh verification of
this publication. The published Lua files were syntax-checked locally.
Live recipient delivery still needs in-game verification for the target build.

## License

The existing [LICENSE](LICENSE) is preserved: copyright 2026 tf4482,
all rights reserved unless otherwise explicitly stated. The parts that come from
Manners are under its MIT License: see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
