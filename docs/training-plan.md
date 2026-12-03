# Training plan

See the [training coverage audit](training-coverage-audit.md) for the
2026-12-02 skill matrix, T2 findings, TDP model and roadmap, and the
[live-validation checklist](live-validation.md) for what has not been seen
in game; this page keeps the operating rules, the current priorities and
the hunt notes.

This is a plan for **attended**, operator-selected sessions. `Zovos-setup.yaml` holds only the shared cambrinth and healing spell sets; the hunt settings live in the `t2` suffix profile. See the [upstream capability matrix](upstream-reference.md#capability-matrix) and [Combat Empath rules](combat-empath.md).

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

## Zovos: priorities (2026-12-02)

From the 17:12Z ranks of 2026-12-01, the [policy file](../profiles/policy/Zovos-training.yaml)
and `ruby tools/training_audit.rb plan`. The reasoning and sources are in the
[coverage audit](training-coverage-audit.md). A low rank alone does not
raise a skill; the order follows the goals.

**Emphasize now**

1. **Empathy** (841). The only requirement for circle 141; circlecheck's
   table says 847. It is the first T2 block. Whether the perceive-health
   walk teaches at this rank has not been measured.
2. **Parry Ability** (559). The lowest defense and one of the two skills
   counted for Weapon TDPs. `priority_defense: Parry Ability` is set. It
   will not help while the creatures are too low to teach it.
3. **Chain Armor** (604). The preferred armor. It learned more than the
   other armor skills (+0.40 in 3.67 h) and needs 6 ranks to pass Light
   Armor and count for Armor TDPs.
4. **Staves** (495) and **Small Blunt** (530), the two primary weapons.

**Cheapest TDP gains** (the lowest counted skill in each pool): Light Armor,
Warding, Stealth (no trainer), Engineering (work orders, manual).

**Maintenance**: the other thirteen weapons, masteries, the remaining
magic, lore and survival skills that are scheduled.

**On hold**: Skinning, Forging, Outfitting, Alchemy, Enchanting (not worth
it now); Thievery, Sorcery (manual).

### Two primary weapons

Staves stays the signature weapon by choice. The second is **Small Blunt**,
not Twohanded Blunt:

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

The broad rotation is kept. `priority_weapons: [Staves, Small Blunt]` is
set; in the installed combat-trainer it only decides which of several
weapons at the same learning state goes first. Giving the primaries more
time would take a second hunt profile that trains only those two.

### Titles

Every weapon rank the five titles ask for is already met, so no weapon
choice can lose them. Stats and favors are not in `EXP ALL`.

| Title | Weapon category | Skill requirements (Elanthipedia, 2026-12-02) | Current | Remaining | Other prerequisites | Status |
| --- | --- | --- | --- | --- | --- | --- |
| Lifeblade | edged | Empathy 500; highest edged 300 | 841; 519 | 0; 0 | Agility 50 | ranks met; Agility not recorded |
| Asketi's Fang | edged | Targeted Magic 500; highest edged 400 | 660; 519 | 0; 0 | last favor from Asketi | ranks met; favor not recorded |
| Exsanguinator | edged | Debilitation 500; highest edged 400 | 642; 519 | 0; 0 | Agility 50 | ranks met; Agility not recorded |
| Hodierna's Hoof | blunt | highest blunt 500 | 530 | 0 | last favor from Hodierna | ranks met; favor not recorded |
| Warrior Empath | any weapon | Targeted Magic 500; highest defense 500; highest worn armor 400; highest weapon 400 | 660; 670; 609; 530 | 0 | Reflex 50, Strength 45 | ranks met; stats not recorded |

Which skills the game counts as "edged" and "blunt" is taken from the skill
names. `ruby tools/training_audit.rb titles` prints this table from a
snapshot; `,zovos-titles find <name>` shows whether the game already offers
a title.

### Armor

Chain first, one secondary. By rank the secondary is Light Armor (609),
which is also the lowest armor skill counted for TDPs. Four armor types are
worn today; Elanthipedia's Armor page says every extra type adds maneuvering
hindrance, which lowers all defenses and Evasion most. The target is two
types: chain where most hits land, light for the rest.

Nothing is changed yet, because the type and coverage of each worn piece
are not confirmed (`APPRAISE`) and no replacement pieces are known. The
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

## Zovos: T2 rotation draft

Since 2026-12-02 every block runs through `zovos-train` (recorded,
time-limited, backed off when it teaches nothing), Parry and the two primary
weapons get priority, and the hunt file sets Guardian Spirit's order itself.
That version is installed but has not run in game; see the
[audit](training-coverage-audit.md#8-recommended-configuration-changes) and
the [live-validation checklist](live-validation.md). The rest of this
section predates that change and describes the blocks themselves.

[`Zovos-t2.yaml`](../profiles/Zovos-t2.yaml) is an opt-in, repository-only
profile. T2 selects a weapon or town block by learning state. `hunting-buddy`
passes the `t2` suffix to `combat-trainer`, which rotates 15 weapon skills.
Town skills each have their own block and their own terminating script
(`attunement health`, `attunement`, `athletics`, `outdoorsmanship`,
`study-art`, `appraisal`, `magic-training`); `crossing-training` is not used
because it never exits and T2 waits for each child to finish. The
four worn armor pieces and shield are the `standard` set, not conditions
that force a new hunt. Melee and Missile Mastery learn alongside their
applicable weapon attacks, not as separate rotation entries. Since
2026-12-01 the hunt also casts one training spell per magic skill
(`combat_spell_training` and `offensive_spells`, mana from `DISCERN`,
charged through the worn khor'vela staff). Out-of-combat spell training, crafting, and other tool- or
route-dependent skills are not configured.

The weapon block is enabled at `start: 32` with a 30-minute hunt of
standard gigantic lachmates (`gigantic_lachmate`, construct mode,
`stop_on` all 15 weapons, `health_threshold: 60`). It is the first block,
gated by Small Blunt with a 25-minute `exp_timers` cooldown, so each hunt is
followed by a town window. Nine town blocks follow at `start: 20`
(Empathy 25) with cooldowns of 10–50 minutes. A first attempt on 2026-12-01
put the town blocks ahead of the hunt; in the next 7-hour session T2 ran 74
town blocks and no hunt. The route from Crossing
uses Alfren's Ferry via `bescort`, which needs fare on hand
(`bescort_fare_handling` is off, so it will not visit a bank).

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
   without starting a hunt. Prove each child separately before setting a
   positive start threshold. T2 restarts its scan from the first block after
   each child returns, and cannot distinguish a safety abort from successful
   training; an untaught skill can trigger the same block repeatedly. Do
   not enable the combat block until safe transitions and abort behavior are
   verified. Keep both startup and shutdown hooks empty for the first trials.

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

No candidate is configured or enabled. Before any offense, independently
verify the actual target has no life essence, equipment handling, current
condition, and a known route and safe exit. Do not copy a zone's room list
into the profile as proof that its route or occupants are safe.
