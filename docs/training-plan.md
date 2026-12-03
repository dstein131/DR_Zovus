# Training plan

See the [training coverage audit](training-coverage-audit.md) for the
2026-12-01 skill matrix, T2 findings, TDP model and roadmap; this page keeps
the operating rules and the current hunt notes.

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

## Zovos: T2 rotation draft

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
followed by a town window. Eight town blocks follow at `start: 20`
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
