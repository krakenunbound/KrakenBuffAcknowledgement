# 2.5.1 — Whisper them what you gave, once it lands

- Returning a buff now **whispers** them a line about the buff you gave, instead of a
  /say line: "I have placed upon thee the Mark of the Wild, Prime, and nature's
  protection with it, for a while." There are 60 new KBA lines across the 10 buffs a
  Forever player can give back, plus Manners' lines about each spell, a trade line
  when the two buffs differ, and sometimes a farewell in your people's voice ("Stone
  and steel keep ye."). `/kba return say` brings back the /say line, and
  `/kba return quiet` turns both off. A saved 2.5.0 "say" setting moves to whisper
  once.
- **The whisper goes out only when the buff reached them:**
  - confirmed when the cast event names them or their buffs show it
  - "probably" when they were visible, online, alive and in range at the press
  - otherwise nothing, with a note in chat
- **Catches a cast that went elsewhere.** When `/target` finds nobody (logged off,
  out of sight), the game casts at whoever was targeted. KBA now warns "Your
  Fortitude went to Tess, not Prime" and offers them again. A buff that never
  appears on them is offered again too.
- The return whisper waits for a thank-you still being typed to the same person, and
  for the gap between replies, so "thank you" always comes first.
- Replay harness: 77/77, adding wrong target, unseen, never landed, offline, probably,
  thank-you ordering, quiet mode, the settings migration and the new lines.

# 2.5.0 — Buff them back, with far more to say

- **Buff-back button.** When KBA works out who buffed you, a button offers your best
  buff for them. One click (or a key bound under Options > Keybindings) runs
  `/target <First Surname>`, `/cast <spell>`, an optional in-character `/say` line,
  then `/targetlasttarget` (or `/cleartarget` when you had no target), so your own
  target comes back. Right-click skips. Up to 5 people queue, each for 2 minutes
  (`/kba return time`). Set up the way Manners verified on Forever: a
  `SecureActionButtonTemplate` registered for `AnyDown` with `pressAndHoldAction`,
  since `[@name]` targeting doesn't resolve on this client.
- Picks the buff by your class and theirs (when known): never the buff they gave you,
  no Intellect or Divine Spirit for warriors and rogues, no Might or Thorns unless
  they're a known melee class, and nothing they're already wearing when that's
  readable. Names are only put in a macro if they're free of control characters,
  `/`, `;`, `\`, brackets and `|`.
- The /say line is armed only when they're visible and in range of the spell, and is
  re-aimed just before each press. A press that casts nothing within 1.5 seconds is
  offered again with the reason (up to 3 tries). In combat the button is left alone
  and updates when the fight ends.
- **More to say.** Whispers now draw on Manners' "In character" lines for your race,
  class, faction, the buff you received and how often you've traded with this
  person, alongside KBA's own buff feelings: about 270 whisper lines, up from about
  125. Lines that say or imply giving something back are kept for the button, which
  has about 1,080. New KBA lines for the Skyborne, and for Hunters and Rogues, which
  Manners has none for.
- Whispers address people by first name in the text ("Thank ye, Prime"), still sent
  to the full "First Surname".
- `/kba status` and `/kba diagnose` show the buff-back state and the last macro.
- Replay harness moved into the repository (`tests/kba_harness.py`): 61/61, adding
  36 buff-back and voice checks.

# 2.4.4 — Whisper Forever players by their full first + last name

- Forever has regional unique names: `UnitName`/`UnitNameFromGUID` return the character's first name and **surname** (e.g. `Prime`, `Arnold`), not a realm. The addon treated the surname as a realm and whispered `Prime-Arnold`. It now follows Blizzard's own rule (`UnitPopupSharedUtil.GetFullPlayerName` / `NameUtil` on the forever branch): when `RegionalUniqueNamesEnabled()`, join them with `CHARACTERNAME_SURNAME_SEPARATOR` (a space) — `Prime Arnold`. Realm qualification is unchanged on clients without regional unique names.
- Outgoing-whisper echo matching, and the exclude-group/exclude-guild checks, now compare names case-insensitively with the surname and realm separators treated alike and the player's own realm suffix ignored, so `Prime Arnold`, `Prime-Arnold` and `Prime-Arnold-<realm>` all match. The live 2.4.3 report showed `outgoing echoes: 0; unknown/no echo: 1` for exactly this mismatch.
- Replay harness: 25/25 (adds whisper target, echo spellings, and an unrelated whisper not being counted). The committed 2.4.3 fails the four name checks.

# 2.4.3 — Caster lookups never give up while the buff is on you

- Remove the 180-second caster-lookup cap. A lookup now lasts as long as the buff itself (its readable expiry, otherwise up to an hour), so a caster hidden through a long fight is thanked as soon as the game reveals them. After the first 20 seconds the lookup backs off to every 2 seconds.
- Every retry re-reads the live aura instead of a stale copy, and a caster GUID read once is remembered and kept authoritative.
- Name a caster GUID from every exact-GUID source: `UnitNameFromGUID`, `GetPlayerInfoByGUID`, a cache of every player seen on a target/mouseover/nameplate/group frame, and a live scan of nearby units. None of these guess; nearby-player and recent-cast heuristics are still never used to pick a recipient.
- Retry open lookups immediately when combat ends, when the target or mouseover changes, when a nameplate appears and when the group changes.
- NPC buffs are recognised as having nobody to thank, instead of holding a lookup open.
- Replay harness: 21/21 (adds a 5-minute hidden caster, GetPlayerInfoByGUID naming, naming from an earlier sighting, naming after targeting 100s later, and an NPC buff). The committed 2.4.2 fails the four identification cases.

# 2.4.2 — Recasts of a buff you already have are thanked

- Fix: if a buff was already on you at login/reload (and so marked "handled"), a new cast of that same buff by another player was suppressed as "existing handled gift" and never thanked. A newly added aura instance outside the 60-second post-loading window, applied within the last 10 seconds, now counts as a new gift. Aura refreshes/updates still never trigger a thank-you, the per-player cooldown still applies, and buffs restored after a reload or zone change are still suppressed.
- Replay harness extended with the live case (MotW up at login, then recast by another druid) plus same-caster recast inside cooldown, plain refresh, reload restoration and a later recast by a different druid: 14/14 pass; without this fix the recast case fails.

# 2.4.1 — Late-readable buffs are thanked

- Fix: a buff that landed while auras were secret (e.g. Power Word: Fortitude cast on you during combat) was misclassified as "zone-restored" once it became readable, because it was already more than 5 seconds old, and was silently skipped. The old-aura check now only applies within 60 seconds of a login, reload or zone change; buffs found later are thanked.
- When combat ends, run a full detection scan (previously only a caster lookup), so buffs received in combat are noticed right away instead of on the next aura change.
- When the caster still can't be identified after retrying, say so in chat instead of failing silently.
- Save the last `/kba diagnose` report to SavedVariables (`DB_BuffResponder.lastDiagnostic`) on logout/reload, so it survives a reload.
- Verified with a mock-client replay (Lua 5.5 via lupa) of the live incident: MotW readable, then Fortitude secret during combat and readable ~90s later. Before: Fortitude never thanked. After: thanked once, no duplicates; zone-restored and post-reload old buffs still suppressed. Live in-game verification pending.

# 2.4.0 — Official Forever launch

- Retarget the official World of Warcraft: Forever launch client (build 1.60.1.70790, product `wowf`). Interface 16001 and `AllowLoadGameType: camelot` are unchanged and match the other Forever addons loading on the live client.
- Promote the 2.3.19 diagnostic build (the full-name fix and the `/kba diagnose` snapshot window) to the release version. Detection, RP text and timing behavior are unchanged from 2.3.19.
- Installed to `_forever_\Interface\AddOns`. Live in-game verification on the launch build is still pending.
- Known gap carried forward: a new buff that only shows up as an update to an existing aura, and can't be found any other way, is still ignored (see LIVE-INVESTIGATION.md).

# 2.3.18 — Zoning, RP and typing timing

- Carry prior buff-pool history across zone transfers, including delayed aura restoration and changed instance IDs. Readable aura application age also suppresses old restoration after loading. Restoration suppression is bounded by the old aura expiration when readable, otherwise 180 seconds; genuinely fresh buffs after that bound can be thanked.
- Treat name API returns as documented unitName/unitServer: preserve the full first-and-last string and punctuation, append a distinct remote server only as a realm suffix, never manufacture a surname. Incomplete/secret primary names stay unresolved; a readable full primary name survives an unreadable server field; live diagnostics flag unexpected name layouts. Group/guild checks retain full names, and queued/cooldown identity uses a readable GUID where available.
- Bind pending identity resolution to its initially readable caster GUID; preserve immutable recipient name/GUID snapshots through the typing delay. Caster selection and vanished unit tokens are not needed when direct aura identity is readable.
- Add `/kba options` and an addon Settings panel for fixed/random typing delay, random range, spacing between replies and per-player cooldown. Preserve saved fixed delays, including four-second legacy values. New defaults are fixed ten seconds, random range eight–fourteen seconds when selected, and three-second spacing.
- Start a full typing pause after identity is resolved, and serialize simultaneous responses through the gap. Delayed recipient resolution cannot turn the default response into an instant reply.
- Keep cooldown independent of typing delay. Zoning cancels queued replies; current pending replies retain their chosen typing delay after options changes.
- Preserve correct existing RP text. Split Water Walking from underwater breath effects, and Divine Spirit from mana-oriented Blessing of Wisdom. Occasional recipient voice fragments can now use verified player class; giver class is never guessed from a spell or scroll. Rank mappings are covered by the mock harness.
- Add `offline_harness_v17.lua` for settings, mapping, login/reload/late-restoration, updated-aura dedupe, typing bounds, send gap, cooldown and canceled callback cases. Independent 21-case regressions and supplied harnesses passed cloud Lua 5.3/5.4 testing; see TEST-RESULTS.md for mock limitations and test-only fixture corrections. Live client verification remains pending.

# 2.3.16 — Forever maintenance build

- Resolve readable player aura caster GUIDs and names without requiring sourceUnit; retain safe unit fallback. Existing RP content and WHISPER channel are unchanged.
- Nearby-cast, tooltip text and targeting-only guesses no longer select automatic recipients; unresolved identity is skipped rather than risking a misaddressed whisper.
- Explicitly secret/restricted or non-player authoritative caster GUIDs cannot be replaced with a different readable source-token player.
- Known caster GUIDs with unreadable names are not replaced by speculative recipients.
- Resolve updated aura instances without resetting handled-gift deduplication.
- Cancel pending work on leaving world; use five-second minimum loading baseline, one-second aura quiet period, and final silent snapshot. Genuine buffs received during settling are intentionally suppressed.
- Bound unresolved caster retries to 180 seconds. No automatic chat retransmission or name-spelling retry.
- Show API attempts, errors, matched outgoing echoes, and unknown outcomes separately with /kba diagnose. An outgoing echo is not confirmation that the recipient received the message.
- Apply at least three seconds of per-player attempt throttling, including failed API calls. Keep handled gifts deduplicated to avoid floods.

Offline verification: all Lua files syntax-parsed with installed luaparser; structural regression checks passed. Runtime harness supplied but not executed because no Lua runtime is installed. Server maintenance prevented live verification. Compatibility improvement and root-cause hypothesis remain unconfirmed until live testing.

Sources: Forever 1.60.1.70124 UI/API mirror, https://github.com/Gethe/wow-ui-source/tree/forever ; caster lookup precedent, https://github.com/DjSinestro1/forever_thanks ; combat-log availability evidence, https://github.com/GudaAddons/HeadHunter/blob/main/Detection/ForeverDeaths.lua .
