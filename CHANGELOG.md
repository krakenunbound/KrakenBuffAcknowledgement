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
