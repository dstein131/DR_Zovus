# Training coverage and TDP audit (2026-12-01)

Scope: the whole repository, the installed DR-Scripts/Lich copies that Zovos
actually runs, and two `EXP ALL` captures from 2026-12-01 (13:32Z before the
first hunt, 17:12Z after ~3.7 h of attended T2). Nothing here changes the live
installation. Regenerate the numbers with the
[offline audit tool](#how-to-regenerate-this-analysis).

Tags: **Confirmed** = read in installed code or observed live for Zovos;
**Inferred** = follows from documented mechanics or code, not yet observed;
**Requires Live Verification** = needs an attended in-game check.

## 1. Executive summary

- The T2 weapon block works. In 3.67 h all 15 configured weapon skills
  except one moved (9–15/34), both masteries reached 28/34 and Perception 26/34
  via HUNT; 10.4 ranks total. **Confirmed.**
- **Light Thrown did not learn at all (0/34)** although configured and
  scheduled, and `exp skill LT` stayed 0/34 immediately after a `whip`
  round. The `whip` override does not train Light Thrown. **Confirmed.**
- Defenses barely moved on gigantic lachmates (Shield 1/34, Parry 1/34,
  Evasion +0.01, armors ≤3/34): creature level 80 is too low for 560–670
  rank defenses. Weapons at ~495–530 still learn there. **Confirmed
  (observation), Inferred (cause).**
- 24 of 52 observed skills are not scheduled by any enabled block. Town,
  magic and crafting training are unconfigured or unverified, not merely
  disabled. **Confirmed.**
- **Circle 141 is blocked by Empathy alone** (`EXP CIRCLE`), which only the
  disabled town block trains. **Confirmed.**
- TDP mechanics changed on 2026-08-13 and `TDP INFO` (2026-12-01) confirms
  the per-skillset pool model to within 0.2 % per pool. For an Empath only
  **2 weapon skills (Parry Ability + Small Blunt)** and **2 armor skills
  (Shield + Light Armor)** earn TDPs; Magic counts 6, Survival 5, Lore 5.
  Thirteen of the fifteen rotated weapons earn no TDPs. **Confirmed.**
- `Zovos-t2.yaml` is installed outside the repository's managed-file
  manifest, and README/architecture/roadmap still say no automation is
  enabled. **Confirmed.**

## 2. Repository audit findings

| Finding | Tag | Detail |
| --- | --- | --- |
| Deploy tooling does not manage the T2 profile | Confirmed | `tools/RuntimeFiles.ps1` specs cover only `Zovos-setup.yaml` and `zovos-status.lic`. `Zovos-t2.yaml` was copied by hand with ad-hoc backups in `.local\backups`, so `status.ps1` cannot detect drift in it. |
| Stale "nothing enabled" statements | Confirmed | `README.md`, `docs/architecture.md`, `docs/roadmap.md`, `docs/combat-empath.md` and `docs/character.md` describe a defaults-only setup. A construct hunt has been live since 2026-12-01. Updated where cheap; the roadmap gates remain valid. |
| `check_yaml.rb` limits `Zovos-setup.yaml` to reviewed keys | Confirmed | Since 2026-12-01 the starter profile carries the worn cambrinth staff, the healing waggle sets (`healing`, `healme`, `vh`) and the Guardian Spirit buff, because plain `,healme`, `,healer` and `,buff` read only that file and every hunt profile inherits it. It still has no `training_list`, so plain `,t2` idles — `,t2 t2` is required. |
| Upstream pins vs installed copies | Requires Live Verification | `docs/upstream-reference.md` pins DR-Scripts `3f9f78a`; the installed `validate.lic` has a `warn_unknown_keys` check and `t2.lic` has `t2_no_kill`, which suggest a newer tree. This audit used the **installed** files as the source of truth. Run `;lich5-update --sync=dr-scripts` status checks manually before relying on the pins. |
| `t2_after_shutdown: []` overrides base `gosafe`/`sell-loot` | Confirmed | Intended for first trials, but a controlled `$T2.shutdown` leaves the character in the hunting area. Document or re-enable `gosafe` after the return route is verified. |
| No test covered profiles until now | Confirmed | `tests/unit/status_test.rb` only tests the status script. `tests/unit/training_audit_test.rb` now covers parsing, coverage, scheduling conflicts, comparison, TDP assumptions and ownership checks (21 tests, 324 assertions). |
| Training plan claimed WHIP trains Light Thrown | Confirmed (wrong) | Observation contradicts it; corrected in `docs/training-plan.md`. |

## 3. Skill coverage matrix

Ranks and mindstates are the 17:12Z capture (after the hunt). "Δ" is ranks
gained in the 3.67 h window. Schedule refers to the working
`profiles/Zovos-t2.yaml`. The town block is `start: 0` (disabled).

### Weapon (Empath tertiary; TDP pool counts top 2: Parry Ability + Small Blunt)

| Skill | Rank | Mind | Δ | Trainer | Coverage | Tag |
| --- | --- | --- | --- | --- | --- | --- |
| Small Blunt | 530 | 15 | +0.47 | combat-trainer (Damaris mace) | configured, scheduled | Confirmed |
| Light Thrown | 528 | **0** | **0.00** | combat-trainer (leather whip, `whip` override) | configured, **not learning** | Confirmed (override does not teach LT) |
| Offhand Weapon | 524 | 9 | +0.45 | combat-trainer (throwing club) | configured, scheduled | Confirmed (after selector fix) |
| Brawling | 521 | 10 | +0.51 | combat-trainer (unarmed) | configured; lachmates resist impact | Confirmed |
| Small Edged | 519 | 10 | +0.43 | combat-trainer (sickle) | configured, scheduled | Confirmed |
| Crossbow | 496 | 12 | +0.46 | combat-trainer (wyndwood crossbow) | configured, scheduled | Confirmed |
| Large Blunt | 495 | 11 | +0.44 | combat-trainer (hhr'ata) | configured, scheduled | Confirmed |
| Twohanded Edged | 495 | 10 | +0.44 | combat-trainer (flamberge) | configured, scheduled | Confirmed |
| Slings | 495 | 10 | +0.54 | combat-trainer (slingshot) | configured, scheduled | Confirmed |
| Staves | 495 | 9 | +0.51 | combat-trainer (Damaris quarterstaff) | configured, scheduled | Confirmed |
| Polearms | 495 | 9 | +0.52 | combat-trainer (glaive) | configured, scheduled | Confirmed |
| Large Edged | 494 | 11 | +0.53 | combat-trainer (dagesse) | configured, scheduled | Confirmed |
| Twohanded Blunt | 494 | 11 | +0.52 | combat-trainer (akabo) | configured, scheduled | Confirmed |
| Bow | 494 | 12 | +0.53 | combat-trainer (Damaris shortbow) | configured, scheduled | Confirmed |
| Heavy Thrown | 493 | 11 | +0.46 | combat-trainer (meteor hammer, `whip` override) | configured, scheduled | Confirmed |
| Parry Ability | 559 | 1 | +0.37 | combat-trainer (indirect) | indirect; too-weak target | Confirmed |
| Melee Mastery | 512 | 28 | +0.52 | combat-trainer (indirect) | indirect | Confirmed |
| Missile Mastery | 509 | 28 | +0.47 | combat-trainer (indirect) | indirect | Confirmed |

### Armor (Empath tertiary; TDP pool counts top 2: Shield Usage + Light Armor)

| Skill | Rank | Mind | Δ | Trainer | Coverage | Tag |
| --- | --- | --- | --- | --- | --- | --- |
| Shield Usage | 613 | 1 | +0.25 | combat-trainer (indirect, leather shield) | indirect; too-weak target | Confirmed |
| Light Armor | 609 | 0 | +0.09 | combat-trainer (indirect, leather helm) | indirect | Confirmed |
| Chain Armor | 604 | 3 | +0.40 | combat-trainer (indirect, hauberk) | indirect | Confirmed |
| Defending | 596 | 0 | +0.26 | combat-trainer (indirect) | indirect | Confirmed |
| Brigandine | 595 | 0 | +0.08 | combat-trainer (indirect, gloves) | indirect | Confirmed |
| Plate Armor | 587 | 0 | +0.07 | combat-trainer (indirect, plate mask) | indirect | Confirmed |

### Magic (Empath secondary; TDP pool counts top 6, Life Magic excluded)

| Skill | Rank | Trainer | Coverage | Needs | Tag |
| --- | --- | --- | --- | --- | --- |
| Arcana | 790 | crossing-training (`use_research`) | available, unconfigured | research settings | Inferred |
| Life Magic | 776 | any Life cast (indirect); research | unconfigured | a working spell block | Inferred |
| Targeted Magic | 660 | combat-trainer `offensive_spells` | unconfigured | construct target; spell list | Requires Live Verification |
| Attunement | 655 | crossing-training (`attunement` walk) | listed, block disabled | Crossing attunement rooms | Inferred |
| Debilitation | 642 | combat-trainer `offensive_spells`; crossing-training `training_spells` | unconfigured | verified non-damaging or construct target | Requires Live Verification |
| Augmentation | 592 | magic-training `training_spells` | unconfigured | known spell, mana, `magic_training_room` | Inferred |
| Warding | 579 | magic-training `training_spells` | unconfigured | as above | Inferred |
| Utility | 572 | magic-training `training_spells` | unconfigured | as above | Inferred |
| Sorcery | 228 | magic-training / crossing-training | unconfigured | runestone or cross-realm spell; justice | Requires Live Verification |

### Survival (Empath secondary; TDP pool counts top 5)

| Skill | Rank | Trainer | Coverage | Needs | Tag |
| --- | --- | --- | --- | --- | --- |
| Evasion | 670 | combat-trainer (indirect) | indirect; +0.01 only | harder target | Confirmed |
| First Aid | 652 | crossing-training | listed, block disabled | compendium/bandages or faskinner | Inferred |
| Locksmithing | 646 | crossing-training; `locksmithing`/`pick` | unconfigured | training boxes, `lockpick_room_id` | Requires Live Verification |
| Athletics | 614 | crossing-training | listed, block disabled; +0.25 observed incidentally | climb route | Inferred |
| Stealth | 583 | crossing-training | unconfigured | hide/stalk area | Inferred |
| Skinning | 578 | combat-trainer `skinning.skin` | off; lachmates not skinnable | skinnable construct, knife | Inferred |
| Perception | 553 | combat-trainer HUNT (base `training_abilities`); crossing-training | configured via base default; 26/34 | — | Confirmed |
| Thievery | 489 | crossing-training (stealing) | unconfigured | separate approval; legal risk | Requires Live Verification |
| Outdoorsmanship | 402 | crossing-training | listed, block disabled | forage area | Inferred |

### Lore (Empath primary; TDP pool counts top 5) and guild skill

| Skill | Rank | Trainer | Coverage | Needs | Tag |
| --- | --- | --- | --- | --- | --- |
| Empathy | 841 | crossing-training (`perceive_health_rooms`) | listed, block disabled; **sole circle-141 requirement** | gate (841+655)/2 ≥ 75 passes | Confirmed (requirement), Inferred (trainer) |
| Tactics | 751 | combat-trainer `training_abilities.Tactics` | unconfigured | non-damaging circle/bob/weave | Inferred |
| Appraisal | 749 | crossing-training | listed, block disabled | `appraisal_training` items | Inferred |
| Scholarship | 684 | crossing-training | listed, block disabled | study book | Inferred |
| Performance | 593 | `performance`, started in the background by `athletics` and `study-art` | indirect, runs during those blocks | worn thin-edged zills observed 2026-12-02; song search unfinished (see troubleshooting) | Confirmed (runs), Requires Live Verification (learning) |
| Engineering | 503 | crossing-training work orders | unconfigured | tools, materials, approval | Requires Live Verification |
| Outfitting | 218 | crossing-training work orders | unconfigured | as above | Requires Live Verification |
| Forging | 145 | crossing-training work orders | unconfigured | as above | Requires Live Verification |
| Enchanting | 145 | crossing-training work orders | unconfigured | as above | Requires Live Verification |
| Alchemy | 130 | crossing-training work orders | unconfigured | as above | Requires Live Verification |

Coverage totals (with inherited base defaults included): 24 configured,
10 indirect, 18 available-but-unconfigured, 0 unsupported. Every observed
skill has a known DR-Scripts owner; none needs a custom trainer.

## 4. Missing training categories

1. **All non-combat training.** The town block is disabled and unverified;
   magic-training is not configured at all. Magic, Lore and Survival are
   Zovos's primary/secondary skillsets and currently gain nothing from T2.
2. **Defense/armor at level.** The lachmate hunt does not challenge 560–670
   rank defenses. A harder construct is needed for Shield, Parry, Evasion,
   Defending and armors (candidate: ashu hhinvi, 500–700, Muspar'i — see
   `docs/training-plan.md`).
3. **Light Thrown** (configured but not learning), **Skinning** (target not
   skinnable), **Tactics** (ability not enabled).
4. **Crafting disciplines** need tools, materials and separate approval.
5. **Healing others, Empathy manipulation**: manual only by project rule;
   not scheduled. Guardian Spirit is script-cast in every hunt since
   2026-12-01 by operator decision (see `docs/combat-empath.md`).

## 5. T2 scheduling findings

| Finding | Tag |
| --- | --- |
| Scan order and `start` semantics: blocks are scanned top to bottom each loop; an array `skill` block is skipped only when **all** listed skills are ≥ `start`; the first eligible block runs and the scan restarts (`t2.lic` 69–104). With 15 weapons at `start: 32`, the hunt block is eligible until every weapon is ≥32, so the town block (even if enabled) would almost never run while weapons lag. | Confirmed |
| `start: 32` matches base `stop_on_high_threshold: 32`, so hunting-buddy's stop condition and T2's eligibility agree. Each hunt is also capped at 30 min, after which T2 rescans and relaunches in place (no extra ferry). | Confirmed |
| Child ownership is clean: T2 kills only scripts it launched (`stop_launched_scripts`, honoring `t2_no_kill`), hunting-buddy stops combat-trainer on exit (`hunting-buddy.lic` 57). No block starts both hunting-buddy and combat-trainer (the audit tool errors on that). | Confirmed |
| No back-off on child failure: if hunting-buddy exits early (missing fare, unreachable zone), T2 rescans immediately and relaunches. Only "nothing eligible" sleeps 60 s. Attended operation is the mitigation. | Confirmed |
| Repeated low-yield cycles: combat-trainer rotates all 15 weapons in each 30-min hunt (~2 min each). Light Thrown consumes a slice with zero gain; Brawling learns slowly (impact-resisted). | Confirmed |
| Suffix confusion: plain `,t2` loads only `Zovos-setup.yaml` (no `training_list`) and idles with avoid/awaken side effects from base defaults. Always `,t2 t2`. | Confirmed |
| `exp_timers` cooldowns are unused at T2 level; fine for a single hunt block, needed once town skills with long cooldowns (Locksmithing 600 s, First Aid 400 s) are added. | Inferred |
| crossing-training's own cap is `crossing_training_max_threshold: 28`, lower than T2's 32; a town block with `start: 32` would be re-entered repeatedly for skills parked at 28–31. Use `start: 28` for town blocks or raise the cap. | Confirmed (code), Inferred (effect) |
| `crossing-training` never exits: its main loop idles when skills are capped and only stops on an external `stop` call (lines 75–90). T2 waits for each child to finish (`execute_actions`), so a T2 block that starts it would hang T2 for good. Since 2026-12-01 the profile uses one terminating script per town skill instead, each with an `exp_timers` cooldown. | Confirmed (code) |

## 6. Combat Empath concerns

- **Shock and offense.** Direct injury to living targets causes Empathic
  Shock; constructs lack life essence and are safe; undead need Absolution.
  `combat-trainer construct` only bypasses the script's own gate — it does
  not classify targets. The lachmate estate is a single-species construct
  zone (rooms 16879–16884). **Confirmed (docs/combat-empath.md sources).**
  Re-verify with `PERCEIVE <creature>` whenever a different creature appears.
- **Awaken Forest spawn are living** despite looking animated. **Confirmed.**
- **Defensive training** needs a harder opponent than lachmates; do not
  compensate by lowering stance. **Inferred.**
- **TM/Debilitation**: damaging spells are shock-safe only on constructs or
  absolved undead; Paralysis is documented non-damaging. Nothing is
  configured. **Confirmed (docs), Requires Live Verification (spell list).**
- **Healing/Empathy**: crossing-training's Empathy routine walks
  `perceive_health_rooms` without patient contact; `healme`/`healer` remain
  manual. Shock status must be confirmed clear before any trial (cassava
  root `TOUCH` messages, 0–8). **Inferred.**
- **Guardian Spirit**: no upstream lifecycle control. Since 2026-12-01 the
  shared profile casts it through `buff_spells` in every hunt and orders the
  warrior aggressive after each cast (operator decision); targeting, stopping and
  dismissal stay manual. **Confirmed (code), Requires Live Verification
  (recast and order behavior).**
- **Resources**: nothing casts today, so mana/concentration budgets are
  unmeasured. Record `PERCEIVE`/`INFO` before enabling magic-training.
  **Requires Live Verification.**
- **Deaths: 25** on record. Keep `health_threshold: 60` and
  `stop_hunting_if_bleeding: true` (base) until defenses are tested on a
  harder target. **Confirmed.**

## 7. TDP findings

Sources: Elanthipedia *Time Development Point* (revision 2026-09-16), the
official announcement of 2026-08-13 (Lyneya), and Zovos's in-game `TDP INFO`
on 2026-12-01. The game output settles what the wiki left ambiguous:

- Per-skillset pools; counted skills = top X eligible by rank; X for an
  Empath is **2 / 2 / 6 / 5 / 5** (Armor / Weapon / Magic / Survival / Lore),
  i.e. guild-required + 1 with a minimum of 2. The wiki chart's Empath row was
  wrong. **Confirmed.**
- Reported averages are floored means of the counted skills (Weapon
  (559+530)/2 → 544; Lore 655.6 → 655). **Confirmed.**
- Lifetime TDPs per pool ≈ (avg·(avg+1)/2) ÷ 200 × payout with payouts
  11/11/10/10/10 and 1 for the guild skill: model vs game — Armor 10 283 /
  10 274, Weapons 8 153 / 8 151, Magic 10 677 / 10 670, Survival 10 033 /
  10 030, Lore 10 742 / 10 740, Guild 1 770 / 1 770. The 200-point pool and
  deposit rule are therefore **Confirmed** (test
  `test_tdp_model_reconciles_with_observed_tdp_info_totals`).
- Parry Ability counts for Weapons; Defending, masteries, Offhand and Life
  Magic do not. **Confirmed.**
- Circling has paid 23 369 TDPs so far and pays 100 + circle through 150;
  attribute purchases generate none. Zovos has spent 64 915 of 75 604 earned.
  **Confirmed.**

What counts for Zovos today (model in `tools/data/tdp-assumptions.yaml`,
counted lists identical to `TDP INFO`):

| Pool | X | Counted skills | Average | Lowest counted (cheapest lever) |
| --- | --- | --- | --- | --- |
| Weapon | 2 | Parry Ability 559, Small Blunt 530 | 544 | Small Blunt (Parry rises only against harder foes) |
| Armor | 2 | Shield Usage 613, Light Armor 609 | 611 | Light Armor |
| Magic | 6 | Arcana 790, TM 660, Attunement 655, Debil 642, Aug 592, Warding 579 | 653 | Warding, then Augmentation |
| Survival | 5 | Evasion 670, First Aid 652, Locksmithing 646, Athletics 614, Stealth 583 | 633 | Stealth, then Athletics |
| Lore | 5 | Tactics 751, Appraisal 749, Scholarship 683, Performance 592, Engineering 503 | 655 | Engineering, then Performance |
| Guild | 1 | Empathy 841 | 841 | Empathy (1 TDP per fill; also the circle blocker) |

Implications (Inferred from the confirmed rules):

1. **The weapon rotation is TDP-inefficient.** Thirteen of fifteen rotated
   weapons add nothing to TDPs; only Small Blunt (and Parry, which needs
   harder opponents) move the Weapon pool. Light Thrown (528) and Brawling
   (521) would displace Small Blunt only after overtaking it, and Light
   Thrown is not learning at all. The rotation is a breadth choice, not a
   TDP one.
2. **Cheapest TDPs sit in the lowest counted skill of each pool.** The next
   rank costs 200 + rank bits (Experience page) and every counted skill moves
   the average equally, so Engineering (503) buys Lore TDPs for about two
   thirds of Tactics' bit cost, Warding/Augmentation are the cheapest Magic
   TDPs, Stealth/Athletics the cheapest Survival TDPs, and Light Armor the
   cheapest Armor TDPs — all currently untrained.
3. **Armor TDPs**: wear light armor where hits land; Chain/Brig/Plate pieces
   earn nothing toward TDPs (they still count for defense).
4. **Circling** is worth 241 TDPs at circle 141 and requires only Empathy;
   it stops after 150.
5. **Measured rate**: 10.4 ranks in 3.67 h across 29 moving skills produced
   no whole-number change in any counted average, so both the model and
   the game agree on ~0 TDPs for the window (`TDP INFO` total unchanged at
   10 689 available). Capture the TDP line in every snapshot.
6. **Rested experience**: 2:54 h stored, 3:27 h usable this cycle. REXP
   triples rank conversion while draining; spend it on Lore/Magic (primary/
   secondary pools) rather than tertiary weapons.

No optimization weights were invented. The tool reports observed TDP deltas
and model estimates side by side and refuses to estimate when `usable` is
false or a pool has fewer than X observed skills.

## 8. Recommended configuration changes

All use supported DR-Scripts keys. The candidate file is
`profiles/proposed/Zovos-t2.yaml` (not deployed; new blocks `start: 0`).

| # | Change | Why | Tag |
| --- | --- | --- | --- |
| 1 | Fix Light Thrown: drop the `whip` override and train it by throwing a Light Thrown item. **Applied to the live profile 2026-12-01**: the weighted haralun throwing club (catalogued Light Thrown \ Light Blunt, already in `gear`) is thrown; combat-trainer retrieves thrown weapons. | Zero-yield slice every cycle; `whip` on the whip confirmed not to teach LT. | Applied; club retrieval and LT mindstate to confirm next cycle |
| 2 | Enable Empathy training first: a tool-free town block (Athletics, Attunement, Empathy, Perception) via crossing-training at `start: 28`. | Empathy is the only circle-141 requirement and the guild TDP pool. | Inferred; one attended walk needed |
| 3 | Add a Self-magic block: `magic-training` with `training_spells` for Warding/Augmentation/Utility from a verified `SPELLS` listing; `start: 28`. | Warding (579) and Augmentation (592) are the two lowest counted Magic skills — cheapest Magic TDPs. | Inferred |
| 4 | Tool-dependent town skills (Appraisal, First Aid, Outdoorsmanship, Scholarship) after their items are confirmed; drop Performance until an instrument exists. | crossing-training removes unservable skills at runtime but wastes a cycle doing so. | Requires Live Verification |
| 5 | Order blocks magic → town → weapons, weapons last at `start: 32`. | First eligible block wins; otherwise 15 lagging weapons starve everything else. | Confirmed (semantics) |
| 6 | Add `training_abilities: {Hunt: 80, Tactics: 30}` after one attended check that circle/bob/weave do not trigger shock. | Tactics 751 is the top counted Lore skill; non-damaging. | Requires Live Verification |
| 7 | Second hunt for defenses: `ashu_hhinvi` (zone exists, 500–700) once route, exits and a `PERCEIVE` check are done; keep lachmates for weapons. Wear light armor where hits land. | Parry, Shield and Light Armor are the counted tertiary skills and are flat on level-80 lachmates. | Requires Live Verification |
| 8 | Manage `Zovos-t2.yaml` with `tools/RuntimeFiles.ps1` (add a `t2` spec) so drift is detectable; stop hand-copying. | Ownership and backup guarantees currently exclude the only active profile. | Confirmed |
| 9 | Re-enable `t2_after_shutdown: [gosafe]` once the return route is verified. | Controlled shutdown should not strand the character. | Requires Live Verification |
| 10 | Always capture `EXP ALL` **with** the TDP line (and `TDP INFO` periodically) before and after sessions; import with `--captured-utc`. | Enables observed-vs-estimated TDP tracking. | Confirmed |
| 11 | Optional TDP-focused weapon suffix (e.g. `Zovos-tdp.yaml`): `weapon_training` limited to Small Blunt (+ Offhand for breadth) with the same gear, used when TDPs matter more than breadth. | Only Small Blunt feeds Weapon TDPs; each skill has its own experience pool so fewer weapons means more time per counted skill. | Inferred |

## 9. Prioritized roadmap

1. **P0 (S)** Light Thrown fix via throwing club (item 1); capture discipline (item 10).
2. **P0 (S)** Bring `Zovos-t2.yaml` under managed deployment (item 8); refresh stale docs.
3. **P1 (M)** Tool-free town block attended walk-through in Crossing — Empathy unblocks circle 141 (item 2); then reorder blocks (item 5).
4. **P1 (M)** Magic self-training block: `SPELLS` capture → `training_spells` → one attended cast per skill → enable (item 3).
5. **P1 (M)** Defensive hunt selection and `PERCEIVE` verification for ashu hhinvi; light-armor loadout review (item 7).
6. **P2 (S)** Tactics ability (item 6); tool-dependent town skills after item checks (item 4).
7. **P2 (S)** Decide whether to run the TDP-focused weapon suffix (item 11); re-run `TDP INFO` after each major change to keep `tools/data/tdp-assumptions.yaml` honest.
8. **P3 (L)** Crafting disciplines (work orders) with separate approvals; Locksmithing supplies; Skinning on a skinnable construct.

## 10. Items requiring verification from the live character

Resolved on 2026-12-01: `TDP INFO` (X values, Parry counts, pool totals),
`EXP CIRCLE` (Empathy only), `exp skill LT` after a `whip` round (0/34),
and `SPELLS` (33 spells, 15 feats). The spell list is configured in
`profiles/Zovos-t2.yaml` (and mirrored in the proposed profile) as
`combat_spell_training` (Refresh, Manifest Force, Blood Staunching) and
`offensive_spells` (Strange Arrow, Lethargy); installed on 2026-12-01 with
the first casts still to be watched.

Still open:

- Throwing-club retrieval when combat-trainer throws it for Light Thrown.
- One attended cast of each drafted spell; whether Lethargy teaches
  Debilitation on a construct; mana and concentration headroom at the
  `DISCERN`-derived amounts; the staff's capacity by `APPRAISE` (200 mana
  is from Elanthipedia) and that it charges while worn.
- One attended `,healme` run on a real wound, and a `friends` list before
  `,healer` treats anyone.
- Whether `Perc Health` (added to the hunt 2026-12-01) moves Empathy in the
  lachmate estate, where every creature is a construct.
- Seven town blocks started and completed repeatedly in the 2026-12-02
  session (Empathy, Attunement, Athletics, Outdoorsmanship, Scholarship,
  Appraisal, Augmentation); whether each one taught was not captured. Still
  unseen: the Warding and Utility blocks, the hunt under the reordered list,
  and the trip between the lachmate estate and Crossing.
- `PERCEIVE` and whether `magic_training_room` is needed for the
  out-of-combat magic block.
- Shock status (cassava root `TOUCH`) before any new offensive or healing trial.
- Owned instrument, study book, compendium, appraisal items, training boxes.
- Crossing routes for `perceive_health_rooms`, attunement and athletics
  (one attended crossing-training run with only the four tool-free skills).
- Return route from the lachmate estate and ferry fare on hand.
- Installed DR-Scripts revision vs the documented pins.

## How to regenerate this analysis

```powershell
$ruby = (Get-Content config\environment.local.json | ConvertFrom-Json).rubyExecutable
& $ruby tools\training_audit.rb import --exp-all exp.txt --character Zovos --captured-utc 2026-12-01T17:12:41Z --output character\snapshots\20261201T171241Z.yaml
& $ruby tools\training_audit.rb report --before character\snapshots\A.yaml --after character\snapshots\B.yaml `
    --profile profiles\Zovos-setup.yaml --profile profiles\Zovos-t2.yaml --base C:\path\to\scripts\profiles\base.yaml --output .local\reports\latest.md
```

Snapshots and reports stay local (`character/snapshots/` and `.local/` are
ignored by Git). Omit `--base` to see only what the repository files
configure; inherited defaults are then reported as unknown, never assumed.
