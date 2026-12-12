# Training plan

See the [training coverage audit](training-coverage-audit.md) for the
2026-12-02 skill matrix, T2 findings, TDP model and roadmap, and the
[live-validation checklist](live-validation.md) for what has not been seen
in game; this page keeps the operating rules, the current priorities and
the hunt notes.

This is a plan for **attended**, operator-selected sessions. The shared
setup holds spell and town trainer settings; the `t2` suffix owns the
default rotation. See the [upstream capability matrix](upstream-reference.md#capability-matrix)
and [Combat Empath rules](combat-empath.md).

## Establish a baseline before choosing activities

1. Confirm the correct character and game instance in an attended connection, then compare cached [DR state](upstream-reference.md#read-only-state-versus-command-helpers) with manually observed values. Record UTC time, instance, source and verification state; distinguish **unknown** from **observed zero**. Keep private captures local and redact any reusable fixtures.
2. Record unmodified skills, percentage to next rank and current learning state separately. The [game's experience reference](https://elanthipedia.play.net/Experience) distinguishes durable ranks from the individual skill's field-experience pool; `DRSkill.getxp` only represents current pool state, with `0` as a fallback for missing data. Compare `DRSkill.list` / `find_skill` plus manual display, not a zero-filled extrapolation. Snapshot recent activity, available resources and condition alongside skill data.
3. Use in-game [`EXP CIRCLE`](https://elanthipedia.play.net/Experience_command) for immediate requirements and upstream `circlecheck` as a secondary report. Use [`INFO`](https://elanthipedia.play.net/Info_command) for available TDPs. The [Empath skillsets](https://elanthipedia.play.net/Empath#Skillsets_and_Common_Races) are Lore primary, Magic and Survival secondary, Weapon and Armor tertiary; that describes the guild, not Zovos's individual gaps, capabilities or preferences.

## Choose one activity at a time

Treat options in this order: (1) stop if safety or state is uncertain; (2) select a user-approved goal or verified circle bottleneck; (3) prefer a compatible skill with learning headroom, known equipment/spell availability and proven locality; (4) verify that it actually teaches at tolerable resource and attention cost; (5) stop or switch rather than capping everything in the same routine. A shortfall in ranks is different from a low current mindstate. A high mindstate means a fuller pool, not proof the skill has adequate ranks. Learn from measured before/after results; do not choose a zone or increase spell load solely to chase mindlock.

| Track | Upstream-first plan | Evidence required before a trial |
| --- | --- | --- |
| Armor and defense | Establish a defensive-only baseline before weapons. Select one actually worn armor mix and stance, then assess learning in Defending, Evasion, Shield Usage and armor as applicable. Configure reviewed `combat-trainer` activity only after preflight. | Actual defenses, armor and hindrance, recovery limits, opponents and clear exit. No uncontrolled offense or unsupported maneuvers. |
| Primary/secondary weapons | Select real weapons and gear sets; use `combat-trainer` rotation, not custom rotations. Check whether each skill teaches on the same permitted species with acceptable roundtime and resource margin. | Ranks, equipment, containers/ammunition, known stance and offense policy. No swapping if required gear is missing. |
| Backtraining | When actual rank gaps require a separate training environment, review a distinct suffix rather than stretching one hunt across mismatched weapons. Reuse `combat-trainer` / `hunting-buddy`. | Confirm lower-tier weapon fit, defensive readiness, exact safe target class, gear and zone/route. Do not copy example hunts from the samples. |
| Magic | Evaluate single known augmentation/warding/utility spells out of combat before adding a `training_spells` configuration or buff set. Treat sorcery as a separate review. Train TM and Debilitation only with approved targets and verified spell behavior; `magic-training`'s skill override does not cover them. | `SPELLS`, actual spell/feat/focus/cambrinth availability, tested mana and concentration headroom, local mana, preparation/cast results, no second cast-slot/cyclic owner. |
| Survival and lore | Use `crossing-training` for individual supported skill activities when their dependencies are ready. Validate each selected activity separately (e.g. Athletics routes, Perception, Appraisal or Scholarship resources) before combining. | Confirm locality, tool/container needs, current skills, and absence of conflicting movement or hands use. Locksmithing/traps and skinning require separate approvals and validated tools/targets. |
| Empathy | Start by evaluating verified health-perception activity. Pinned `crossing-training` uses town `perceive_health_rooms` and an average Empathy/Attunement rank gate of 75; this is its own eligibility check, not a general game threshold. Defer Manipulate or patient healing until individually approved. | Known route, abilities, ranks, concentration, current shock/condition and live evidence the activity teaches. No unattended healing or training on unknown patients. |
| Crafting | Select a proven discipline/toolset and reuse that discipline's scripts or `workorders`. Use a standalone trial with no repairs, purchases, discard or item transfer outside the approved plan. | Known ranks/techniques, instructions or logbook, tools, containers, materials, location and budget. No inference from Empath career/hobby allowances. |

## Configure and execute only after approval

- Prefer the smallest verified settings set for one activity. Add `Zovos-<suffix>.yaml` only when there is a concrete and tested difference; understand the [top-level override order](upstream-reference.md#profiles-and-validation). Validate both syntax and resolved settings in the approved environment; inspect inherited defaults and child hooks.
- `hunting-buddy` supports duration and configured skill stops (`stop_on` and `stop_on_low` with applicable thresholds); those are training controls, not health, connectivity or creature-class guarantees. Set supported thresholds based on observations, not guessed universal numbers. Keep the operator's shorter initial timebox even if no configured stop fires.
- Start only one active workflow. Assign ownership of movement, hands/gear, engagement, casting and cyclic state, and stop only owned children. A manual abort must not start a different trainer, sell loot, or guess a recovery path. Confirm that there are no pending transfers or conflicting actions before switching. Return control on uncertainty without silently retrying.
- Record outcome, elapsed time, verified skill deltas, learning states and stop reason. Use repeated observations to identify attainable rank goals or resource bottlenecks. Missing data or a capped mindstate should not be recorded as zero learning efficiency.

Begin with manual selection. Revisit `t2` only after at least two individually proven activities need start thresholds and safe transitions; audit `training_list`, the startup and shutdown hooks, and child ownership first. `training-manager` already joins town and hunt routines but can broaden side effects. Do not add a competing scheduler unless a specific requirement remains unmet by upstream configuration.

## December 4 operating plan: what the 43 blocks actually showed

The corrected offline report reads **43 records, none rejected**. The earlier
327.1-minute subtotal excluded a maintenance-ending hunt and a blocked start.
The observed totals are **401.1 minutes in blocks**, 181.0 with combat-trainer
running, 62.3 with go2 running, and 3.1 between nearby blocks. These are
sampled script runtimes, not proof of fighting every second or a complete
accounting of play. Manual maintenance outside a measured session has no
duration in this log. Only 1/10 main hunt decisions ended normally; the five
generic wrapper terminations do **not** identify who stopped them.
New hunt samples distinguish trainer uptime from fresh `ASSESS` evidence
that a creature is targeting Zovos. This is sampled contact, not a count
of attacks. No game command is sent to fill a gap in telemetry. The original
43 records have no such field; their active engagement time is unknown.

1. **Restore productive time, not longer sessions.** Resolve the backpack
   backlog, gem routing and condition first. See the [loot workflow](loot-maintenance.md),
   [Empath workflows](empath-workflows.md) and [construct trial](combat-empath.md).
   Keep the two lachmate legs for manual weapon backtraining. The recorded Parry,
   Shield and Evasion rank changes (+0.39, +0.10, +0.01 in 4.05 hours of
   blocks that included combat) justify a separate defense trial, not an
   automatic move to more dangerous opponents.
2. **Empathy is the near-term advancement goal.** The last recorded rank in
   these blocks was 842.87: **4.13 ranks to 847**, **11.13 to 854**. Verify
   with `EXP EMPATHY` and `EXP CIRCLE`. Five completed health walks learned:
   16 peak mindstates over 19.7 minutes (~0.81/min); all five also raised
   Attunement. The separate power walk taught one state in 64 seconds. Keep
   health walking as a supplement and remove the redundant scheduled walk,
   not its underlying upstream trainer. Compare attended patient and plant
   work at comparable starting mindstates; no measured winner for Zovos yet.
3. **Test harder magic without altering combat protection.** The December 4
   `SPELLS` listing confirms Vigor, Tranquility, Gift of Life, Iron
   Constitution, Lay Ward, Refresh, Manifest Force and Blood Staunching.
   December 3 trainer output includes successful preps at 17, cambrinth
   charges and discharges, MAF replacing its active protection, and Refresh
   being rejected in favor of a stronger existing effect. For 16 attempts
   per spell, the trainer reported 0 or 1 gain per MAF/Refresh attempt,
   versus up to 2 for BS. The block-level peak rates were **0.057/min**
   Warding and Augmentation, **0.478/min** Utility. These are different
   measurements: a short-lived +1 repeated several times is not +several
   states above the start. Not evidence of a blanket casting failure, an
   exact effective mana total, or that blindly increasing mana will help.

   **December 5 town selection:** At the observed 592.58 Augmentation,
   [Vigor](https://elanthipedia.play.net/Vigor) has about 207 ranks of
   headroom to its published upper end (80-800), while
   [Refresh](https://elanthipedia.play.net/Refresh) is already about 193
   ranks past its listed range (0-400). Vigor is a dedicated noncyclic
   Augmentation spell in the installed spell map. It replaces only the
   Augmentation entry in the [shared town profile](../profiles/Zovos-setup.yaml),
   with auto-mana still enabled. This is a range-based choice, not a
   prediction of exact experience per cast or proof of the fastest spell.
   The installed and [pinned `magic-training`](upstream-reference.md#capability-matrix)
   both read shared `training_spells`; T2 does not use the stationary suffix.
   Combat Refresh, Warding, Utility, the scheduler, and the Rage tattoo
   are unchanged. [Tranquility](https://elanthipedia.play.net/Tranquility)
   shares Vigor's published range but trains both Warding and Augmentation;
   it remains a [stationary Warding trial](../profiles/Zovos-magic.yaml).
   [Aesandry Darlaeth](https://elanthipedia.play.net/Aesandry_Darlaeth)
   has a higher published ceiling, but is cyclic and would require separate
   mana and cyclic-slot validation.
   The private Dec 4 spellbook inventory preserves all 33 names from six
   observed chapters under `character\snapshots`, not the game transcript.

   In clear room 851, healthy, unshocked, empty cast slot, no patient, other
   caster or combat scripts, run `SPELLS`, `PERCEIVE SELF`, `DISCERN VIGOR`
   and `DISCERN TRANQUILITY`. The trial also requires the positively
   identified cassava root to give the zero-shock diagnostic; unknown stops
   before a cast. Verify mana, cambrinth, intended self target,
   and whether a stronger version is already active. Try **one**:
   `,zovos-stay magic Augmentation` or `,zovos-stay magic Warding`.
   Use `,zovos-stay magic Utility` as the BS control. Check the actual game
   reply, skill and remaining resources. `,kill zovos-stay` cancels; do not
   retry a fizzle, backfire or ambiguous outcome. Compare repeated *separate*
   trials from similar low starting states and the same observation window;
   immediate net states/minute can miss a delayed pulse. Before resuming
   scheduled town casting after deployment, confirm that Vigor prepares
   and casts safely in room 851. Compare subsequent completed town blocks
   to the Refresh baseline; count recovery time when comparing sustainable
   rates. Hold off on repeated casting if mana, recovery, or learning is poor.
4. **Outdoorsmanship:** room 851 produced both successful `collect rock
   practice` responses and repeated explicit futility messages. More
   attempts in a depleted room are not the fix. The wrapper now ends that
   block on the verified reply without moving rooms. Keep the successful
   route, ten-attempt cap and normal cooldown; do not remove the backoff.
5. **TDPs and Engineering:** in the latest *complete* existing `EXP ALL`
   available for import (Dec 2; not today's state), the lowest counted skills
   were Small Blunt 531 (Weapon), Light Armor 609 (Armor), Warding 579,
   Stealth 583 and Engineering 503. Empathy alone feeds Guild. These counts
   use the [pool model](../tools/data/tdp-assumptions.yaml) reconciled with
   `TDP INFO`: 2/2/6/5/5 for Armor/Weapon/Magic/Survival/Lore; a new whole
   average adds its rank to the pool, and 200 points pay 11/11/10/10/10,
   or 1 for Guild. Compare live `TDP INFO`, especially at rank ties; never
   infer pool membership from an incomplete block log.

   **Engineering trial, not a scheduled shopping trip:** run `INVENTORY
   LIST`, `EXP ENGINEERING` and `READ MY <identified instruction book>` in
   safety. Identify a recipe that teaches, the owned tool for each step, the
   material and expendable quantity. No such complete kit was verified in
   Zovos's records; nearby crafters' tools are not his. Once consumption is
   approved, make **one** ordinary item using the book instructions. Record
   starting/peak/ending ranks and mindstate, minutes and material cost.
   `,zovos-empathy craft 300` observes up to five minutes without crafting;
   `,send to zovos-empathy done` marks the end of the single verified
   manual craft. Use `,zovos-empathy workorder 600` for a comparable manual
   order window; it cannot commission, buy, bundle or turn in anything.
   An ordinary craft avoids order travel, bundling, quality rejects and
   deadlines. Compare a single approved order only if there is also a
   logbook, suitable society and budget for replacements. Installed
   `workorders carving`/`shaping`/`tinkering` can travel, buy supplies and
   hand over items; **do not start these to discover equipment**. Prefer
   ordinary crafting unless the measured return including travel, cost and
   payout justifies the order. No speculative tools or purchases configured.

### Reproduce the private comparison

`blocks` reads `lichDataDir` and `characterName` from the ignored local
environment config, **not** `lichRoot\data`. Confirm the active directory
with `,e echo DATA_DIR` during an attended session. Pass `--log` to analyze
a frozen copy instead. Keep only sanitized snapshots under `character\snapshots`
and any local inputs under `.local`; never publish game logs.

```powershell
$ruby = (Get-Content config\environment.local.json | ConvertFrom-Json).rubyExecutable
& $ruby tools\training_audit.rb blocks
& $ruby tools\training_audit.rb blocks --log .local\zovos-train-Zovos.jsonl
& $ruby tools\training_audit.rb blocks --log .local\zovos-train-Zovos.jsonl --snapshot character\snapshots\2026-12-02-Zovos.yaml --policy profiles\policy\Zovos-training.yaml
```

For the next **fresh** snapshot, in a safe room record the UTC capture time
and manually issue `EXP ALL`. Save only that reply to `.local\exp-all.txt`.
The imported Dec 2 observation has no exact timestamp; do not invent one.
For time-based rates, collect two independently timestamped snapshots.

```powershell
# Set $capturedUtc to the actual ISO UTC capture time, not the analysis time.
& $ruby tools\training_audit.rb import --character Zovos --exp-all .local\exp-all.txt --captured-utc $capturedUtc --output character\snapshots\after.yaml
& $ruby tools\training_audit.rb report --before character\snapshots\2026-12-02-Zovos.yaml --after character\snapshots\after.yaml --profile profiles\Zovos-setup.yaml --profile profiles\Zovos-t2.yaml --policy profiles\policy\Zovos-training.yaml
```

### Implementation map

| Change | Files to review |
| --- | --- |
| Backpack handoff, pinned-ID box pass, pouch routing and cash limits | [Loot entry point](../scripts/custom/zovos-loot.lic), [box checks](../scripts/custom/zovos-loot-box.rb), [loot support](../scripts/custom/zovos-loot-support.rb), [loot regressions](../tests/unit/loot_test.rb), [operator commands](loot-maintenance.md) |
| Safe checkpoints, self-healing and measured manual methods | [Recovery](../scripts/custom/zovos-recover.lic), [shared condition checks](../scripts/custom/zovos-empath-support.rb), [method observer](../scripts/custom/zovos-empathy.lic), [plant preflight](../scripts/custom/zovos-plant.lic), [guild](../profiles/Zovos-guild.yaml) and [plant](../profiles/Zovos-plant.yaml) settings, [attended procedure](empath-workflows.md) |
| Hunting and town training | [Ashu overlay](../profiles/Zovos-ashu.yaml) and [observer](../scripts/custom/zovos-ashu.lic), [construct comparison](combat-empath.md), [stationary magic overlay](../profiles/Zovos-magic.yaml) and [one-cast wrapper](../scripts/custom/zovos-stay.lic), [T2 schedule](../profiles/Zovos-t2.yaml), [block monitor](../scripts/custom/zovos-train.lic) and [stop command](../scripts/custom/zovos-stop.lic) |
| Runtime audit, circle and TDP comparison | [Private log writer](../scripts/custom/zovos-block-record.rb), [CLI](../tools/training_audit.rb), [audit model](../tools/lib/training_audit.rb), [block report](../tools/lib/training_audit/block_log.rb), [policy report](../tools/lib/training_audit/policy.rb), [Zovos goals](../profiles/policy/Zovos-training.yaml) |
| Packaging and verification | [Future deployment manifest](../tools/lib/deploy.rb), [private-data exclusions](../.gitignore), [offline regression suites](../tests/unit), [live checklist](live-validation.md). The backpack census was already committed as `1ea41b2`; subsequent changes require separate approval to deploy. |

## Zovos: priorities (2026-12-03)

From the 17:12Z ranks of 2026-12-01, the [policy file](../profiles/policy/Zovos-training.yaml)
and `ruby tools/training_audit.rb plan`. The reasoning and sources are in the
[coverage audit](training-coverage-audit.md). A low rank alone does not
raise a skill; the order follows the goals.

**Emphasize now**

1. **Empathy** (841). The only requirement for circle 141; circlecheck's
   table says 847. It is the first town block. Whether the perceive-health
   walk teaches at this rank has not been measured.
2. **Parry Ability** (559). The lowest defense and one of the two skills
   counted for Weapon TDPs. `priority_defense: Parry Ability` is set. It
   will not help while the creatures are too low to teach it.
3. **Chain Armor** (604). The preferred armor. It learned more than the
   other armor skills (+0.40 in 3.67 h) and needs 6 ranks to pass Light
   Armor and count for Armor TDPs.
4. **Twohanded Edged** (495), **Staves** (495) and **Twohanded Blunt** (494):
   flamberge, quarterstaff and akabo, in that priority order.

**Cheapest TDP gains** (the lowest counted skill in each pool): Light Armor,
Warding, Stealth (now configured in combat), Engineering (work orders, manual).

**Maintenance**: the other twelve weapons, masteries, the remaining
magic, lore and survival skills that are scheduled.

**On hold**: Skinning, Forging, Outfitting, Alchemy, Enchanting (not worth
it now); Thievery, Sorcery (manual).

### Signature weapons

The signature set reflects the owner's weapon choices, not a claim about
TDP efficiency:

| Candidate | Rank | Counts for Weapon TDPs | Notes |
| --- | --- | --- | --- |
| Small Blunt | 530 | yes | Highest weapon. One-handed, so parry and shield both stay in use. Already past the 500 blunt ranks Hodierna's Hoof asks for. |
| Small Edged | 519 | no | Already past the 400 edged ranks of every edged title. |
| Staves | 495 | no | Signature. |
| Twohanded Edged | 495 | no | — |
| Twohanded Blunt | 494 | no | The earlier preference; nothing in ranks, TDPs or titles favors it. |
| Large Edged | 494 | no | — |

All six learned at about the same rate on lachmates (+0.43 to +0.53 ranks
in 3.67 h), so efficiency does not separate them. Lachmates list a 550
ceiling, which Small Blunt will reach first.

The first lachmate leg loads `sig` after `t2` and trains only the three
signature skills. The second keeps the 15-skill rotation, including Small
Blunt, the only actual weapon skill currently in the Weapon TDP pool.
`priority_weapons` breaks ties in learning state; it does not prescribe a
strict attack order.

### Titles

Every weapon rank the original five titles ask for is already met. Stats
and favors are not in `EXP ALL`.

| Title | Weapon category | Skill requirements (Elanthipedia, 2026-12-02) | Current | Remaining | Other prerequisites | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Lifeblade | edged | Empathy 500; highest edged 300 | 841; 519 | 0; 0 | Agility 50 | ranks met; Agility not recorded |
| Asketi's Fang | edged | Targeted Magic 500; highest edged 400 | 660; 519 | 0; 0 | last favor from Asketi | ranks met; favor not recorded |
| Exsanguinator | edged | Debilitation 500; highest edged 400 | 642; 519 | 0; 0 | Agility 50 | ranks met; Agility not recorded |
| Hodierna's Hoof | blunt | highest blunt 500 | 530 | 0 | last favor from Hodierna | ranks met; favor not recorded |
| Warrior Empath | any weapon | Targeted Magic 500; highest defense 500; highest worn armor 400; highest weapon 400 | 660; 670; 609; 530 | 0 | Reflex 50, Strength 45 | ranks met; stats not recorded |

Which skills the game counts as "edged" and "blunt" is taken from the skill
names. `ruby tools/training_audit.rb titles` prints this table from a
snapshot and also tracks Hodierna's Fist, Fury's Touch, Faebound and
Dreadnaught. The audit checks Dreadnaught against 850 in a weapon and 730
in worn armor. The snapshot is 320 ranks short in Small Blunt and 121 short
in Light Armor; Shield Usage does not count for that requirement. After
scanning, `,zovos-titles find <name>` shows whether the game offered a title.

### Armor

Chain first, one secondary. By rank the secondary is Light Armor (609),
which is also the lowest armor skill counted for TDPs. Four armor types are
worn today; Elanthipedia's Armor page says every extra type adds maneuvering
hindrance, which lowers all defenses and Evasion most. The target is two
types: chain where most hits land, light for the rest.

Nothing is changed yet, because the type and coverage of each worn piece
and of the candidate chain replacements are not confirmed (`APPRAISE`). The
`standard` gear set stays as it is, so the current armor can always be put
back. combat-trainer's `cycle_armors` can swap owned pieces during a hunt if
a second set is wanted later.

### Defenses

Evasion 670, Shield 613 and Parry 559 gained 0.01, 0.25 and 0.37 ranks in
3.67 h on lachmates, whose listed range ends at 550. The stance is not the
cause: combat-trainer already gives 100% to the defense that is learning
least. What is needed is a creature that teaches. Ashu hhinvi (constructs,
500–700) would cover Parry and Shield but, by an Elanthipedia note, not
Evasion at 670. Changing zone needs approval and a watched trial.

## Zovos: T2 rotation

[`Zovos-t2.yaml`](../profiles/Zovos-t2.yaml) selects Crauyarin scuttlers
through `def` for the main and fallback hunt slots. It still uses
`start: 35` and the 60-minute main cooldown. The wrapper will not start
either leg until the [attended checks](live-validation.md#crauyarin-scuttler-defense-trial)
pass. The two lachmate legs remain available for manual weapon backtraining
with `,zovos-train t2 hunting-buddy t2`. Keep ferry fare on hand.

The Empathy walk has a 30-minute cooldown. The shared
[`perceive_health_rooms`](../profiles/Zovos-setup.yaml) overrides the
[upstream Crossing route](https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/data/base-town.yaml):
it replaces the True Bard D'Or shop (19078), where the apprentice blocked
the hunt handoff, with the Pine Needle Path checkpoint (851). Upstream
[`attunement`](https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/attunement.lic)
resets its route position when the list changes, but can still finish early
or resume partway through later. The hunt still checks the actual room;
the route is not a guarantee of clearance. Other town trainers (magic,
Athletics, Locksmithing, First Aid, Scholarship, Appraisal and
Outdoorsmanship) have 60-minute cooldowns and yield to older due town
blocks. The fallback hunt can use otherwise idle time, but the wrapper
skips already-full hunts and paces blocked or unproductive ones. Stealth
uses the upstream combat trainer, not a new movement script. See the
[live-validation checklist](live-validation.md) for what still needs
attended confirmation. A cooldown is a minimum gap, not a promised cadence.

Before enabling either block:

1. In a safe room, verify item condition, exact command selectors, draw/stow,
   and loading/unloading for the bow, crossbow and slingshot. Your quiver
   listed arrows, bolts and matte indurium spheres (cataloged as Rock ammo).
   Confirm `LOAD` selects the expected ammunition and that it can be recovered.
   The installed Lich 5.25.0 equipment helpers have special handling for
   `portal`; confirm actual retrieval there rather than trusting recursive
   inventory indentation. The iron sickle has already been checked in the
   kirmiko pocket. The weapon inventory lists the Damaris mace, quarterstaff
   and shortbow there at the same time. Verify each can be drawn directly;
   the draft does not configure automatic transformations. The wyndwood
   crossbow is the selected heavy crossbow; the other crossbows and shortbow
   in the eddy are not part of this rotation.
2. The [weighted haralun throwing club](https://elanthipedia.play.net/Weapon:Weighted_haralun_throwing_club)
   is cataloged as Light Blunt, which qualifies for
   [tertiary offhand use](https://elanthipedia.play.net/Offhand_Weapon_skill#Restrictions);
   the Medium Edged sickle does not. The profile selects `throwing club`
   for offhand melee and does not throw it (the game does not accept
   `haralun` as a keyword for this item). Brawling uses empty hands; it
   does not draw the hand claws or swap the worn brawling gear. Verify both
   skills independently. The [leather whip](https://elanthipedia.play.net/Weapon:Braided_ice-veined_leather_whip_arrayed_with_knots_of_blued_moonsilver)
   and [meteor hammer](https://elanthipedia.play.net/Weapon:Vicious_agonite_meteor_hammer_terminated_with_blackened_skulls)
   were both configured with a `whip` attack override. Heavy Thrown learned
   (11/34) but Light Thrown did not (0/34, re-checked with `exp skill LT`),
   so since 2026-12-01 Light Thrown uses the thrown
   [throwing club](https://elanthipedia.play.net/Weapon:Weighted_haralun_throwing_club)
   with no override; confirm the club is retrieved after each throw. See the
   [coverage audit](training-coverage-audit.md#8-recommended-configuration-changes).
3. Verify a known exit and each target with
   [`PERCEIVE <creature>`](https://elanthipedia.play.net/Perceive_command#Empath_Options);
   require an explicit absence of life essence. Recheck health, shock and
   resources, and do the defensive and single-weapon trials first. The
   trainer's `construct` option does not perform that classification itself.
   For town skills, verify the room, paths, instrument, study supplies and
   related defaults rather than inheriting the stock Crossing route blindly.
4. After an approved installation, `,validate t2` checks the resolved YAML
   without starting a hunt. Prove each block separately before running
   `,t2 t2`. Use the wrapper's block log, not T2's "Completed" banner, to
   distinguish observed learning from a skip, an interruption, or a child
   that returned without teaching.

### Candidate hunt review (2026-12-01)

The supplied `EXP ALL` output reports weapon ranks of 493-530, Parry 559,
Shield 613 and Evasion 670. These are user-reported observations, not an
independently verified combat baseline.

For a Crossing-based character, the first candidate to investigate is
[standard gigantic lachmates near Leth Deriel](https://elanthipedia.play.net/index.php?title=Gigantic_lachmate_(1)&oldid=688908).
The reference classifies them as constructs and lists a 350-550 skill
range. The [Premium variant](https://elanthipedia.play.net/index.php?title=Gigantic_lachmate_(2)&oldid=676957)
lists 375-625 and requires Premium access. Installed DR-Scripts provides
`gigantic_lachmate` and `gigantic_lachmate_stairs`, respectively, but its
zone comments instead list 350-400 and 375-425. Published ranges are
anecdotal; this disagreement requires an attended learning check, not an
assumption that either variant teaches all 15 weapon skills. Both references
also report resistance to Brawling/impact damage.

[Ashu hhinvi near Muspar'i](https://elanthipedia.play.net/index.php?title=Ashu_hhinvi&oldid=591414)
are another construct candidate, with a listed 500-700 range and installed
zone `ashu_hhinvi`. They are not local to Crossing and can swarm up to four;
they are not an automatic first-return hunt.

[`Zovos-def.yaml`](../profiles/Zovos-def.yaml) is the next attended defense
trial: Crauyarin scuttlers (listed 515–725 ranks, with dabbling reported
near 770 Evasion). The T2 default points here but cannot start unverified.
Three scuttlers can make Crystal Dart
lethal before an orderly exit; the trial requests a stop at two and caps
the combat leg at five minutes. Follow the [scout and measurement steps](live-validation.md#crauyarin-scuttler-defense-trial)
before considering a rotation change. Scuttlers drop gems and can be
skinned, but the first trial measures defenses only, with no loot stows or
skinning.
