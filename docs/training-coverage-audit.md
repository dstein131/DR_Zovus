# Training coverage and TDP audit (2026-12-02)

This is the historical audit of the earlier rotation. For the current
profile, trainer coverage and preflight, see the [training plan](training-plan.md)
and [live checklist](live-validation.md). In particular, the prior weapon
priorities, scheduler and deployment commands do not describe the current
installation.

Scope: the whole repository, the installed DR-Scripts and Lich copies Zovos
runs (files dated 2026-11-30, read only), Elanthipedia pages read on
2026-12-02, and the two `EXP ALL` captures of 2026-12-01 (13:32Z and 17:12Z).
The audit itself changed nothing in the live installation; the profile and
scripts it led to were installed afterwards ([section 8](#8-recommended-configuration-changes)).
Nothing has been run in game.

**The 17:12Z capture is the latest complete skill dump.** It was taken after
3.67 h of the weapon hunt and *before* the town blocks, combat magic and
Guardian Spirit were added that evening. Every statement below about town
training, magic and Guardian Spirit therefore comes from reading code, not
from measurement.

Tags: **Confirmed** = read in installed code or observed live for Zovos;
**Inferred** = follows from code or documented mechanics, not yet observed;
**Requires Live Verification** = needs an attended in-game check
([checklist](live-validation.md)).

## 1. Executive summary

- **The brief's historical ranks do not all match the dump.** The highest
  weapon is Small Blunt at 530 (not 850) and the highest armor skill is
  Shield Usage at 613 (not 730). The rest agree to within a rank: Empathy
  841, Arcana 790, Life Magic 775, Tactics 751, Evasion 670, Shield 613,
  Parry 559 and Staves 495. **Confirmed.**
- **All 52 skills are classified.** With the profile as audited: 28 explicitly
  scheduled, 13 trained indirectly, 3 not covered (First Aid, Locksmithing,
  Stealth), 5 not worth prioritizing, 3 manual. "Not scheduled" in the
  earlier audit was never "not trained": Arcana, Life Magic, defenses,
  armor and masteries learn as side effects. **Confirmed (classification).**
- **T2 can be held forever by one block.** Above 450 Athletics the
  `athletics` script repeats its climb until Athletics gains; if the climb
  stops teaching, it never returns and T2 waits. Nothing in T2 skips a block
  that never teaches. Until 2026-12-02 the weapon block had no cooldown and
  sat last, where the town blocks starved it (section 5).
  **Confirmed (code).**
- **`start: 32` is right and must not be raised.** It equals hunting-buddy's
  stop threshold. Above it, T2 would start hunts that end at once, in a
  loop. In practice fifteen weapons never all reach 32, so the hunt always
  runs its full 30 minutes whenever no town block is due. **Confirmed (code).**
- **Lachmates no longer teach defenses**, and weapons are close to the same
  ceiling: Elanthipedia lists them at level 80 with a 350–550 range. Evasion
  (670), Shield (613) and Parry (559) are all above it and barely moved;
  weapons are 493–530. **Confirmed (observation), Inferred (cause).**
- **Four armor types are worn at once**, which Elanthipedia says adds
  maneuvering hindrance for every extra type. Chain Armor learned most
  (+0.40 ranks) but sits 6 ranks short of counting for Armor TDPs.
  **Confirmed (all four armor skills gained ranks); armor class of each
  piece Requires Live Verification.**
- **Every weapon threshold for the five Empath titles is already met**
  (edged 519 ≥ 400, blunt 530 ≥ 500). What is unknown is stats and favors.
  **Confirmed against the Elanthipedia title pages; the game's TITLE list
  Requires Live Verification.**
- **The old shared profile sent an aggressive order** immediately after a
  Guardian Spirit cast. The shared and T2 profiles now request defensive
  behavior with the combat-trainer `command:` hook. **Confirmed (code);
  requires attended verification of the reply.**
- **A controlled shutdown does not strand the character**: hunting-buddy
  returns to the safe room itself before T2 regains control. The earlier
  audit said otherwise. **Confirmed (code).**

What was built in response (tested offline only):

| Need | Change |
| --- | --- |
| See what each block teaches | `zovos-train.lic` records rank, percent and learning state before and after every block; `training_audit.rb blocks` summarizes the log |
| Stop a dead block monopolizing T2 | `zovos-train` skips a block for 30 minutes after three runs with no progress, and `max=` puts a time limit on every town block |
| Stay safe between blocks | `zovos-train` will not start a block while bleeding, stunned, dead or under `health_threshold`, and asks T2 to shut down |
| Parry and Chain first | `priority_defense: Parry Ability`; a policy file and `training_audit.rb plan` that check armor, defenses and priorities against real ranks |
| Weapons and titles | `priority_weapons: [Staves, Small Blunt]`; `training_audit.rb titles` |
| Guardian Spirit safeguards | defensive order in shared and T2 profiles, sent with `command:`; `zovos-guardian.lic` watches the warrior |
| Locksmithing | a drafted block, switched off until a training box is confirmed |

`Zovos-t2.yaml`, `zovos-train.lic` and `zovos-guardian.lic` were installed
on 2026-12-02 after this audit, with Lich and Genie closed; none has run in
game yet. That install predates the defensive order. See
[section 8](#8-recommended-configuration-changes).

## 2. Repository audit findings

| Finding | Tag | Detail |
| --- | --- | --- |
| Deploy tooling manages two files | Confirmed | `tools/RuntimeFiles.ps1` covers `Zovos-setup.yaml` and `zovos-status.lic`. `Zovos-t2.yaml`, `zovos-titles.lic` and now `zovos-train.lic` and `zovos-guardian.lic` are copied by hand, so `status.ps1` cannot see drift in them. |
| Installed files match the repository | Confirmed | The installed `Zovos-setup.yaml`, `Zovos-t2.yaml`, `zovos-status.lic`, `zovos-titles.lic`, `zovos-train.lic` and `zovos-guardian.lic` are byte-identical to the repository copies (SHA-256, 2026-12-02 19:31Z). The previous `Zovos-t2.yaml` is in `.local\backups\manual-t2-20261202T193144401Z-14cffaba`. |
| Upstream pins are older than the installed tree | Confirmed | `docs/upstream-reference.md` pins DR-Scripts `3f9f78a`; the installed `t2.lic` has `t2_no_kill` and `validate.lic` has `warn_unknown_keys`. This audit used the installed files. |
| Existing automation was reused | Confirmed | T2, hunting-buddy, combat-trainer and the per-skill trainers stay in charge. No scheduler was added: `zovos-train` is started by T2 like any block script and starts exactly one script. |
| Upstream already detects dead weapons and spells | Confirmed (code) | `combat_trainer_gain_check` (off by default, upstream suggests 5) drops a weapon that stops gaining; `combat_trainer_magic_gain_check: 3` (base default, on) drops `cast_only_to_train` spells, which covers Strange Arrow and Lethargy. |
| No test covered profiles or scheduling | Confirmed | Now covered: see [testing](#testing). |
| Earlier audit said shutdown strands the character | Confirmed (wrong) | hunting-buddy walks to `safe_room` at the end of every run (`hunting-buddy.lic` 371–372). |

## 3. Skill coverage matrix

Ranks and learning states are the 17:12Z capture. Δ is ranks gained in the
3.67 h weapon hunt before it (10.4 ranks in total). Classes are for the
profile installed on 2026-12-02; before it, Locksmithing was "Not covered".
Regenerate with `training_audit.rb plan`.

Classes: **S** explicitly scheduled · **I** trained indirectly · **D**
available but disabled · **N** not covered · **W** not currently worth
prioritizing · **M** requires manual or supervised training.

### Lore (Empath primary) and the guild skill

| Skill | Rank | Mind | Δ | Class | Trained by | Tag |
| --- | --- | --- | --- | --- | --- | --- |
| Empathy | 841 | 0 | +0.00 | S | `attunement health` walk (first block); `Perc Health` in the hunt | Requires Live Verification |
| Tactics | 751 | 0 | +0.00 | S | combat-trainer `Tactics` ability | Inferred |
| Appraisal | 749 | 0 | +0.00 | S | `appraisal` (art gallery) | Requires Live Verification |
| Scholarship | 683 | 0 | +0.00 | S | `study-art scholarship` | Requires Live Verification |
| Performance | 592 | 0 | +0.00 | I | `athletics` and `study-art` start `performance`; worn zills seen 2026-12-02, song search unfinished (see troubleshooting) | Requires Live Verification |
| Engineering | 503 | 0 | +0.00 | M | work orders: materials, tools, approval | — |
| Outfitting | 217 | 0 | +0.00 | W | far below the counted Lore skills | — |
| Enchanting | 144 | 0 | +0.00 | W | as above | — |
| Forging | 144 | 0 | +0.00 | W | as above | — |
| Alchemy | 130 | 0 | +0.00 | W | as above | — |

### Magic (Empath secondary)

| Skill | Rank | Mind | Δ | Class | Trained by | Tag |
| --- | --- | --- | --- | --- | --- | --- |
| Arcana | 790 | 0 | +0.01 | I | every non-cyclic `use_auto_mana` cast charges the worn staff | Inferred |
| Life Magic | 775 | 0 | +0.00 | I | every Life spell cast, in town and in the hunt | Inferred |
| Targeted Magic | 660 | 0 | +0.00 | S | Strange Arrow; Guardian Spirit's warrior | Inferred |
| Attunement | 655 | 0 | +0.00 | S | `attunement` power walk | Requires Live Verification |
| Debilitation | 642 | 0 | +0.00 | S | Lethargy in the hunt | Requires Live Verification |
| Augmentation | 592 | 0 | +0.00 | S | Refresh: `magic-training` and the hunt | Inferred |
| Warding | 579 | 0 | +0.00 | S | Manifest Force: as above | Inferred |
| Utility | 572 | 0 | +0.00 | S | Blood Staunching: as above | Inferred |
| Sorcery | 228 | 0 | +0.00 | M | backlash and justice; restricted for Empath circles | — |

### Survival (Empath secondary)

| Skill | Rank | Mind | Δ | Class | Trained by | Tag |
| --- | --- | --- | --- | --- | --- | --- |
| Evasion | 670 | 0 | +0.01 | I | combat-trainer; lachmates too low | Confirmed |
| First Aid | 652 | 0 | +0.00 | N | `first-aid` needs an owned compendium or textbook | — |
| Locksmithing | 646 | 0 | +0.00 | D | drafted `locksmithing` block, `start: 0` | Requires Live Verification |
| Athletics | 614 | 1 | +0.25 | S | `athletics` (Arthelun rocks climbing practice) | Requires Live Verification |
| Stealth | 583 | 0 | +0.00 | N | no block; combat-trainer's stealth attacks are off | — |
| Skinning | 578 | 0 | +0.00 | W | lachmates are not skinnable | Confirmed |
| Perception | 553 | 26 | +0.81 | S | combat-trainer `Hunt` ability | Confirmed |
| Thievery | 489 | 0 | +0.00 | M | fines and jail; restricted for Empath circles | — |
| Outdoorsmanship | 402 | 0 | +0.00 | S | `outdoorsmanship` collecting | Requires Live Verification |

### Weapon (Empath tertiary)

| Skill | Rank | Mind | Δ | Class | Trained by | Tag |
| --- | --- | --- | --- | --- | --- | --- |
| Parry Ability | 559 | 1 | +0.37 | I | combat-trainer, while a melee weapon is held | Confirmed |
| Small Blunt | 530 | 15 | +0.47 | S | Damaris mace | Confirmed |
| Light Thrown | 528 | 0 | +0.00 | S | throwing club since the evening of 2026-12-01 | Requires Live Verification |
| Offhand Weapon | 524 | 9 | +0.45 | S | throwing club | Confirmed |
| Brawling | 521 | 10 | +0.51 | S | unarmed | Confirmed |
| Small Edged | 519 | 10 | +0.43 | S | sickle | Confirmed |
| Melee Mastery | 512 | 28 | +0.52 | I | melee attacks | Confirmed |
| Missile Mastery | 509 | 28 | +0.47 | I | ranged attacks | Confirmed |
| Crossbow | 496 | 12 | +0.46 | S | wyndwood crossbow | Confirmed |
| Twohanded Edged | 495 | 10 | +0.44 | S | glaes flamberge | Confirmed |
| Staves | 495 | 9 | +0.51 | S | Damaris quarterstaff | Confirmed |
| Slings | 495 | 10 | +0.54 | S | finivire slingshot | Confirmed |
| Polearms | 495 | 9 | +0.52 | S | lifesculpted glaive | Confirmed |
| Large Blunt | 495 | 11 | +0.44 | S | ka'hurst hhr'ata | Confirmed |
| Large Edged | 494 | 11 | +0.53 | S | steel dagesse | Confirmed |
| Twohanded Blunt | 494 | 11 | +0.52 | S | lifesculpted akabo | Confirmed |
| Bow | 494 | 12 | +0.53 | S | Damaris shortbow | Confirmed |
| Heavy Thrown | 493 | 11 | +0.46 | S | meteor hammer | Confirmed |

### Armor (Empath tertiary)

| Skill | Rank | Mind | Δ | Class | Trained by | Tag |
| --- | --- | --- | --- | --- | --- | --- |
| Shield Usage | 613 | 1 | +0.25 | I | worn shield | Confirmed |
| Light Armor | 609 | 0 | +0.09 | I | a worn piece of that type | Confirmed |
| Chain Armor | 604 | 3 | +0.40 | I | as above | Confirmed |
| Defending | 596 | 0 | +0.26 | I | all defensive contests | Confirmed |
| Brigandine | 595 | 0 | +0.08 | I | a worn piece of that type | Confirmed |
| Plate Armor | 587 | 0 | +0.07 | I | as above | Confirmed |

## 4. Gaps

1. **Defenses** (Evasion, Shield, Parry) and Tactics get nothing useful from
   lachmates. See [section 6](#6-combat-findings).
2. **First Aid** and **Stealth** have no trainer. Both are counted for
   Survival TDPs. First Aid needs a compendium or textbook that has not been
   confirmed; Stealth would need combat-trainer's stealth attacks or a town
   routine, neither reviewed.
3. **Locksmithing** had no trainer in the audited profile. Burglary is the
   only locksmithing-related hook in T2 (`t2_burgle_every_block: false`);
   it is breaking and entering, and stays off. A finite `locksmithing`
   block is drafted but off: it needs an owned daily training box named in
   `training_box_list`, `pick_live_boxes: false` and lockpicks on a ring.
4. **Performance** learns only if an instrument is worn; none has been seen.
5. **Targeted Magic and Debilitation** are cast at lachmates whose range
   tops out at 550, below both skills. combat-trainer's
   `combat_trainer_magic_gain_check` stops casting a `cast_only_to_train`
   spell after three casts with no gain, so mana is not wasted for long.
   Guardian Spirit's warrior is then the only Targeted Magic source.
6. **Nothing after 17:12Z on 2026-12-01 has been measured.** That includes
   all nine town blocks, combat magic, Guardian Spirit and the Light Thrown
   fix.

## 5. T2 scheduling findings

From the installed `t2.lic`, `hunting-buddy.lic` and the trainer scripts.

| Finding | Tag |
| --- | --- |
| T2 runs the first block, top to bottom, with a skill below `start` and no active cooldown, waits for its scripts to exit, then rescans from the top. A block with a list of skills is eligible while **any** of them is below `start`. | Confirmed |
| Only a block whose `skill` is one name found in `exp_timers` has a cooldown (`has_cooldown?` looks the raw value up). A block with a list of skills never has one, so such a block ahead of others starves them. | Confirmed |
| **Town blocks ahead of the hunt starve it.** In the session logged on 2026-12-02 (about seven hours, town blocks first, cooldowns of 10–15 minutes) T2 started 74 town blocks and no hunt, Warding or Utility block: one pass of the town blocks takes about an hour, so one of them was always eligible. The hunt is now the first block, gated by the single skill Small Blunt so it can carry a 25-minute cooldown; the town blocks fill that window, and the two art gallery blocks (about 15 minutes each) alternate on 50-minute cooldowns. | Confirmed (log), Requires Live Verification (new order) |
| Learning state is 0–34 (`DRSkill.getxp`). `start: 32` equals `stop_on_high_threshold` (base 32): hunting-buddy ends a hunt when **all** `stop_on` skills reach 32, or after 30 minutes. A higher `start` would let T2 start hunts that end at once. | Confirmed |
| Nine of the ten scripts are finite. `attunement` stops at its room limit, `outdoorsmanship` at its attempt count, `study-art` and `appraisal` after one gallery pass (7 rooms, 34 works), `magic-training` after its minutes, `hunting-buddy` at its duration. | Confirmed |
| **`athletics` is not certain to end.** Above 450 ranks it runs `climb_practice`, which loops `until done_training?` (+15 learning states or 29/34) with no attempt limit. Zovos has 614 ranks. | Confirmed |
| A block that ends below `start` is retried after its cooldown, forever. Three ten-minute `magic-training` blocks with fifteen-minute cooldowns alone can fill the schedule if they stop teaching. | Confirmed |
| If hunting-buddy exits early (no fare, bleeding, unreachable zone) T2 cannot restart it until the hunt block's cooldown passes (25 minutes since 2026-12-02; before that it restarted at once). | Confirmed |
| T2 kills only scripts it started; hunting-buddy stops combat-trainer and its `during` scripts on exit; T2, hunting-buddy and combat-trainer each release cyclic spells on exit. | Confirmed |
| A script T2 cannot find is skipped with an error, and the scan repeats. For the weapon block that is a tight loop of errors, so **the profile must be installed together with `zovos-train.lic`**. | Confirmed |
| `priority_weapons` only breaks ties among weapons at the same learning state (`sort_by_rate_then_rank`). It is not a weight. | Confirmed |

`zovos-train` closes these: it gives every town block a time limit, backs a
block off after three runs with no measurable progress, waits a minute
instead of returning at once when a cooldown-less block does not run, and
refuses to start a block while the character is hurt. `training_audit.rb`
reports each of the conditions above for any profile.

### What the block log can and cannot say

Lich exposes rank, percent to the next rank and learning state (0–34) per
skill. It exposes **no numeric experience**. For each block `zovos-train`
compares the block's own skills before and after:

| Outcome | Meaning |
| --- | --- |
| rank gain | a whole rank was gained |
| state gain | the learning state rose: the block taught |
| earned only | the rank fraction rose but the learning state did not: experience was converted, which can come from a pool filled earlier. Not a failure, not proof either |
| none | no change at all: counts toward the back-off |
| unknown | the skill was not in Lich's cache, or the block did not run |

"The script ran" is a separate fact (`result`): completed, timed out, failed
to start, skipped, blocked as unsafe, not owned, or interrupted. Nothing is
estimated from elapsed time.

## 6. Combat findings

- **Lachmates and defenses.** Gigantic lachmates are level 80 constructs
  with a 350–550 range (Elanthipedia; the installed zone comment says
  350–400). Evasion gained 0.01 ranks in 3.67 h, Shield 0.25, Parry 0.37.
  Changing stance cannot fix a creature that is too low. **Confirmed
  (observation), Inferred (cause).**
- **Stance.** With no `priority_defense`, combat-trainer puts 100% in the
  defense with the lowest learning state, then the lowest rank, so Parry
  already gets 100% whenever the three are level. `priority_defense: Parry
  Ability` makes that unconditional when the held weapon can parry. Shield
  page: experience goes to every defense you are stanced to use. **Confirmed
  (code).**
- **Weapon swapping.** Parry works against melee attacks with the weapon in
  the right hand (Elanthipedia). The base profile stances Bow, Crossbow,
  Slings and Offhand Weapon as Evasion, Shield, Parry, so Parry gets nothing
  during those four turns of the fifteen. An arm-worn shield penalizes stick
  bows (loading and accuracy) but not slings, thrown weapons or crossbows;
  its protection is reduced by 25%. **Confirmed (references and base.yaml).**
- **Fast kills.** An aggressive warrior plus fifteen weapons kills quickly,
  which means fewer attacks to defend against. `dance_threshold` keeps
  creatures alive for defense training but stops weapon training while it
  applies, and the warrior would kill them anyway. No change is proposed
  while the creatures cannot teach defenses. **Inferred.**
- **A harder hunt.** Ashu hhinvi (constructs, level about 100, 500–700,
  Muspar'i) would teach Parry (559) and Shield (613). An Elanthipedia note
  says Evasion soft-caps there around 660, so they would **not** teach
  Evasion at 670. They swarm up to four and are far from Crossing. No zone
  was changed. **Requires Live Verification and approval.**
- **Armor.** Four armor skills gained ranks, so four types are worn; the
  policy allows two. Which piece is which type and what it covers needs
  `APPRAISE`; names are not evidence. combat-trainer's `cycle_armors` can
  swap pieces during a hunt, but only between pieces that are owned.
  `health_threshold: 60` is unchanged. **Confirmed / Requires Live
  Verification.**
- **Guardian Spirit.** combat-trainer casts it only when it is not in the
  active-spell list, so it is not summoned twice (`check_buffs`). With
  `command:` it waits up to ten seconds for a warrior in the room, then
  sends the order with no reply check. Elanthipedia: an aggressive warrior
  attacks any creature in the room, including other warriors, and attacking
  another player's creature may give them consent. hunting-buddy only
  settles in a room with no other player; nothing reacts if one arrives
  later, which is what `zovos-guardian` reports. **Confirmed (code and
  reference); reply text and loss behavior Require Live Verification.**
- **Shock.** combat-trainer attacks only with `construct` set, which the
  hunt passes. Nothing classifies each target. No cached shock state is
  exposed to scripts, so `zovos-train` cannot check it. **Confirmed.**

## 7. TDP findings

Sources: Elanthipedia *Time Development Point* (revision 2026-09-16), the
official announcement of 2026-08-13, and Zovos's `TDP INFO` on 2026-12-01.

- Per-skillset pools; counted skills are the top X eligible by rank; X for
  an Empath is **2 / 2 / 6 / 5 / 5** (Armor / Weapon / Magic / Survival /
  Lore). **Confirmed.**
- Lifetime TDPs per pool ≈ (avg·(avg+1)/2) ÷ 200 × payout, payouts
  11/11/10/10/10 and 1 for the guild skill; the model reproduces every pool
  in `TDP INFO` within 0.2%. **Confirmed.**
- Parry Ability counts for Weapons; Defending, masteries, Offhand Weapon and
  Life Magic count for nothing. **Confirmed.**

| Pool | X | Counted skills | Lowest counted |
| --- | --- | --- | --- |
| Weapon | 2 | Parry Ability 559, Small Blunt 530 | Small Blunt |
| Armor | 2 | Shield Usage 613, Light Armor 609 | Light Armor |
| Magic | 6 | Arcana 790, Targeted Magic 660, Attunement 655, Debilitation 642, Augmentation 592, Warding 579 | Warding |
| Survival | 5 | Evasion 670, First Aid 652, Locksmithing 646, Athletics 614, Stealth 583 | Stealth |
| Lore | 5 | Tactics 751, Appraisal 749, Scholarship 683, Performance 592, Engineering 503 | Engineering |
| Guild | 1 | Empathy 841 | — |

What follows for the goals:

1. **Parry is both the priority defense and half of the Weapon pool.** It
   needs a creature that teaches it.
2. **Small Blunt is the only weapon that earns TDPs.** Staves at 495 would
   have to pass it to count.
3. **Chain Armor earns no TDPs until it passes Light Armor** (6 ranks).
   After that, prioritizing Chain and earning Armor TDPs are the same thing.
4. **Four counted skills have no trainer**: Stealth and Engineering (the
   lowest counted in their pools), First Aid and Locksmithing.
5. **Circle 141** needs Empathy; circlecheck's table puts it at 847 ranks
   (6 to go), 7 more per circle through 150. `EXP CIRCLE` named Empathy but
   not the number. Circling pays 241 TDPs at 141.

## 8. Recommended configuration changes

Historical recommendations for the December 2 profile:

Each uses a key or script behavior read in the installed copies. Rows 1–4
and 6–8, and the hunt-file half of row 5, are in `profiles/Zovos-t2.yaml`
and were **installed on 2026-12-02**. At the time, the shared-file half of
row 5 was staged separately. Both profiles now use the defensive order.

| # | Change | Why | First attended run |
| --- | --- | --- | --- |
| 1 | Run every block as `zovos-train t2 [max=N] <script>` | Record what each block teaches; back off dead blocks; refuse to start when hurt | Install the script with the profile; watch one block of each kind |
| 2 | `max=` on every town block (15–30 min) | `athletics` can loop forever; a stuck walk would too | Confirm no block needs longer than its limit |
| 3 | `priority_defense: Parry Ability` | Parry is the lowest defense and counted for Weapon TDPs | Watch stance changes in one hunt |
| 4 | `priority_weapons: [Staves, Small Blunt]` | Tie-breaker toward the two primaries | None; it changes order only |
| 5 | Guardian Spirit: `command: warrior to behavior defensive` in both profiles; `during: [zovos-guardian]` in T2 | Defensive order after a cast; the watcher reports loss and company | Capture the game's reply, confirm learning, and watch a natural recast |
| 6 | `stop_on_high_threshold: 32` written out | Lets the tool check `start` against it | None; it is the inherited value |
| 7 | `Locksmithing` block at `start: 0` | Finite trainer ready once a box is confirmed | Name the box, set `pick_live_boxes: false`, then `start: 20` |
| 8 | `t2_after_shutdown` stays `[]` | A shutdown asked for because the character is hurt should move nothing | — |

Not changed, on purpose:

- **A harder hunting zone.** Needs approval, a route, an exit and `PERCEIVE`.
- **Armor changes.** No owned alternatives are known. The `standard` gear
  set is kept so the current armor can always be restored.
- **`combat_trainer_gain_check`.** It could drop a slow but learning weapon;
  the block log will show whether it is needed.
- **A dedicated primary-weapon hunt.** Real weighting needs a second hunt
  profile with only the primaries; that duplicates the gear list and is
  worth doing only once the log shows how the rotation shares time.
- **First Aid, Stealth, Performance, crafting.** Items or approval missing.

## 9. Next verification priorities

1. **P0** Run the first attended cycle with the installed profile, following
   the checklist; capture `EXP ALL` before and after.
2. **P0** Read the block log after one session (`training_audit.rb blocks`).
   It answers what has never been measured: which town blocks teach, whether
   Arcana and Life Magic move, whether Light Thrown is fixed.
3. **P1** `APPRAISE` the five worn pieces; record them in the policy; decide
   the two armor types.
4. **P1** Choose and verify a hunt that teaches Parry and Shield.
5. **P1** Record Agility, Reflex and Strength from `INFO` and the last favor;
   check available titles with `;zovos-titles find` after a scan.
6. **P1** Verify the two daily-box selectors, stocked lockpick ring, and
   textbook study before using the combined rotation.
7. **P2** Compare the signature-leg weapon time, Stealth and town skill
   changes in the block log. Engineering work orders remain manual.

## 10. Items requiring verification from the live character

See the [live-validation checklist](live-validation.md) for commands and
expected results. In short: every town block's first run; combat magic and
cambrinth; Guardian Spirit's order, reply and recast; `zovos-train` and
`zovos-guardian` in Lich; armor classes; stats and favors for titles; the
exact Empathy requirement for circle 141; daily-box and textbook training.

The later 26-minute lachmate hunt was cut short by a disconnect. It showed
limited weapon progress and stronger Targeted Magic and Perception
progress, but no measured improvement in Evasion, Tactics, Augmentation,
Warding or Debilitation. The 12-hour schedule replay is **not** another
measurement: with estimated lengths it runs all blocks, and with town
blocks at their limits it runs every nonfallback block with zero modeled
idle and a longest town wait of 469 minutes. Neither establishes learning
gains or a guaranteed cadence.

## Testing

All offline; no test connects to the game or starts Lich.

| File | Covers |
| --- | --- |
| `tests/unit/train_test.rb` | `zovos-train`: recording, the five progress outcomes, unknown data, back-off, cooldown-less blocks, unsafe states, ownership, time limits, interruption, report and reset |
| `tests/unit/guardian_test.rb` | `zovos-guardian`: lost warrior, repeated drops, shared room, exit conditions, no commands sent |
| `tests/unit/block_log_test.rb` | block log parsing, malformed lines, streaks, summary |
| `tests/unit/schedule_test.rb` | script references, termination, arguments, cooldowns, hunt thresholds and safety, shutdown, Guardian Spirit settings |
| `tests/unit/plan_test.rb` | six-way classification, title eligibility, armor policy, priorities |
| `tests/unit/profiles_test.rb` | the repository profiles: healing and combat magic unchanged, gear and weapons unchanged, blocks finite |
| `tests/unit/cli_test.rb` | the `blocks`, `titles`, `plan` and `report` commands |
| `tests/unit/training_audit_test.rb` | `EXP ALL` import, snapshots, coverage, comparison, TDP model |

## How to regenerate this analysis

```powershell
$ruby = (Get-Content config\environment.local.json | ConvertFrom-Json).rubyExecutable
# Import a pasted EXP ALL (include the Time Development Points line).
& $ruby tools\training_audit.rb import --exp-all exp.txt --character Zovos --captured-utc 2026-12-01T17:12:41Z --output character\snapshots\20261201T171241Z.yaml
# Classification, priorities, armor, weapons and titles.
& $ruby tools\training_audit.rb plan --before character\snapshots\A.yaml --after character\snapshots\B.yaml `
    --profile profiles\Zovos-setup.yaml --profile profiles\Zovos-t2.yaml `
    --policy profiles\policy\Zovos-training.yaml --output .local\reports\plan.md
# Full report; add --base C:\path\to\scripts\profiles\base.yaml for inherited defaults.
& $ruby tools\training_audit.rb report --before A.yaml --after B.yaml --profile ... --policy profiles\policy\Zovos-training.yaml
# Title progress only.
& $ruby tools\training_audit.rb titles --snapshot character\snapshots\B.yaml --policy profiles\policy\Zovos-training.yaml
# What each block taught: copy <Lich>\data\zovos-train-Zovos.jsonl somewhere private first.
& $ruby tools\training_audit.rb blocks --log .local\zovos-train-Zovos.jsonl
```

Snapshots, logs and reports stay local (`character/snapshots/` and `.local/`
are ignored by Git). Without `--base`, inherited defaults are reported as
unknown, never assumed.
