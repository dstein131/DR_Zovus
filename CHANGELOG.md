# Changelog

## Unreleased

- Define the existing `standard` armor and shield in the shared profile
  so the hunt return can restore them without a suffix.
- Make Crauyarin scuttlers the default T2 hunt, blocked pending attended
  verification. Keep lachmates available for manual weapon backtraining.
  Request a scuttler retreat below the Enrichment threshold.
- Keep the Crossing Empathy walk out of the True Bard D'Or shop so its
  apprentice does not block the next T2 hunt. Use Pine Needle Path as
  the replacement stop without weakening the loot guard.
- Stop T2 at the loot preflight if the running Lich lacks the bounded
  capture API; give loot and Empath checkpoints explicit restart guidance.
- Summon Zovos's custom Guardian Spirit in both the shared and T2 profiles
  without changing mana selection or defensive behavior.
- Allow the guarded T2 loot checks at the safe room when Lich verifies
  only the observed non-hostile Shadow Servant is present.
- Skip automatic gem pickup on both T2 hunts so a full pouch cannot stall
  the trainer's gem stows. Keep coin collection and recognize the observed
  full-pouch warning for an orderly stop.
- Select Vigor for town Augmentation training at Zovos's current ranks.
  Keep Refresh in combat and retain the existing auto-mana settings.
- Recognize both loot handoffs in the offline audit. Report observed
  throughput, completion and stop causes using Lich's configured data path.
  Track the next two Empathy targets and contributing-skill changes.
- Use health walks for supplemental Attunement; stop a collection block on
  the site's explicit futility reply. Trial Vigor and Tranquility one cast
  at a time without changing combat buffs or default hunt selection.
- Add separate attended checkpoints for held-box clearance, gem routing,
  minor self-recovery and measuring manual guild/plant/craft trials.
  Add a non-offensive Ashu observer and a comparison of construct grounds.
  No patient transfer, sale, disposal, new hunt or restart is automatic.
- Pause T2 for loot maintenance at the configured burden or backlog threshold.
  Add an attended loot report and a one-shot, verified personal teller deposit.
- Add opt-in Rage tattoo support for the normal T2 construct legs, disabled
  until verified; add supervised community plant preflight and separate
  stationary guild and magic-only modes.
- Enable treasure pickup in both T2 lachmate legs without boxes or skinning.
  Configure attended gem sales and Kronar deposits, keeping three silver.
- Give flamberge, quarterstaff and akabo a signature-only lachmate leg
  before the 15-skill maintenance leg. Keep the existing worn armor and
  default zone; add an experimental, manual-only scuttler overlay.
- Use a cooldown-driven main hunt, an Empathy window, fair town blocks,
  and a paced fallback. Add combined town magic, daily-box Locksmithing,
  textbook First Aid and upstream Stealth training. No live boxes or
  burglary.
- Record peak learning, rank drain, sampled travel/combat and time in
  hand. Add offline schedule replay and four title targets.
- Add `zovos-stop` for orderly shutdown and an attended, bounded
  `zovos-stay` trial without room navigation.
- Replace PowerShell deployment with `tools/deploy.rb` for ten project
  files, SHA-256 verification, private backups, and guarded rollback.

### Earlier iterations

- Set Guardian Spirit to defensive after each combat-trainer cast in the
  shared and T2 profiles, replacing the aggressive order.
- Start Zovos's zills training at `concerto` instead of cached `folk`. Document
  how to set the Lich variable on another PC and check Performance learning.
- Fix T2 starving the hunt: with the town blocks first, a 7-hour session ran
  74 town blocks and no hunt, Warding or Utility block. The hunt is now the
  first block, gated by Small Blunt with a 25-minute cooldown, and the two
  art gallery blocks take turns on 50-minute cooldowns. Document the
  `performance` song search that floods `play`/`stop play`.
- Fix `zovos-train.lic`, `zovos-guardian.lic` and `zovos-titles.lic` failing
  at start with "embedded document meets end of file": a bare `Usage:` line
  in the header comment is a script label to Lich, which cut each file
  there. The script tests now load files the way Lich does and refuse such
  a line.
- Audit T2 training against the installed scripts and the 2026-12-01
  `EXP ALL` (see `docs/training-coverage-audit.md`). Findings: the
  `athletics` block is not certain to end above 450 ranks; nothing skips a
  block that never teaches; the weapon block has no cooldown; lachmates no
  longer teach defenses; four armor types are worn; every weapon rank the
  five Empath titles ask for is already met.
- Add `zovos-train.lic`: T2 starts it in place of a block's script. It
  records rank, percent and learning state before and after, limits the
  block's time (`max=`), skips a block for 30 minutes after three runs with
  no measurable progress, does not start while the character is bleeding,
  stunned, dead or under `health_threshold`, and then asks T2 to shut down.
  It sends no game commands. Sixteen unit tests.
- Add `zovos-guardian.lic`: runs beside a hunt and warns when Guardian
  Spirit is up with no warrior in the room, when it keeps dropping, or when
  another player is present. It only reports. Eight unit tests.
- Change `Zovos-t2.yaml`: every block through `zovos-train` with time
  limits on the town blocks, `priority_defense: Parry Ability`,
  `priority_weapons` for Staves and Small Blunt, Guardian Spirit's
  aggressive order set in the hunt file with `command:`, and a Locksmithing
  block that is switched off. Weapons, gear, zone, spells and
  `health_threshold` are unchanged; a test fails if they drift. Installed by
  hand on 2026-12-02 with `zovos-train.lic` and `zovos-guardian.lic`, after
  a backup; not yet run in game.
- Stage in `profiles/proposed/Zovos-setup.yaml` the removal of Guardian
  Spirit's aggressive order from the shared file. Not deployed: that file is
  managed by `deploy.ps1`.
- Add `profiles/policy/Zovos-training.yaml` (goals) and three
  `training_audit.rb` commands: `plan` (six-way skill classification,
  priorities, armor and weapon checks, schedule findings), `titles`
  (requirements from the Elanthipedia title pages against current ranks) and
  `blocks` (what each recorded block taught). The schedule checks report
  scripts that never exit, missing cooldowns, a hunt `start` above
  hunting-buddy's stop threshold and unsafe Guardian Spirit settings.
- The trainer map now counts Arcana and Life Magic as trained indirectly by
  cambrinth charging and spell casts, and knows the `locksmithing`,
  `first-aid` and `burgle` scripts.
- Add `docs/live-validation.md`: the attended steps that have not been run.
- Correct the earlier audit: a controlled T2 shutdown does not leave the
  character in the hunting area; hunting-buddy returns to the safe room.
- Add `zovos-titles.lic`: scans `TITLE PRE LIST` for every category, keeps
  the result in Lich's per-character variables, and searches or chooses a
  title by name. Upstream `titlecheck.lic` lists one category at a time and
  cannot search or choose; the category names and list format follow it. The
  reply to `TITLE ... CHOOSE` is shown, not judged. Seven unit tests.
- Rebuild town training in `Zovos-t2.yaml` as nine enabled blocks ahead of
  the hunt, one terminating script per skill (Empathy, Attunement,
  Athletics, Outdoorsmanship, Scholarship, Appraisal, and out-of-combat
  Augmentation, Warding and Utility) with `exp_timers` cooldowns; the old
  blocks called `crossing-training`, which never exits. Add `Tactics` to the
  hunt's abilities and out-of-combat `training_spells` to `Zovos-setup.yaml`.
  The audit tool gains a `block:COMMAND` trainer condition.
- Add combat magic to `Zovos-t2.yaml` from the `SPELLS` listing of
  2026-12-01 (`combat_spell_training` and `offensive_spells`),
  mirrored in the proposed profile. The
  audit tool now counts spell entries that name their skill and
  `combat_spell_training` as trainers.
- Add Guardian Spirit to `buff_spells` in `Zovos-setup.yaml` by operator
  decision after a manual trial, so every hunt gets it: `combat-trainer`
  summons and recasts it and orders the warrior aggressive after each cast.
- Add `Perc Health` to the hunt's `training_abilities` for in-combat
  Empathy; whether it teaches among constructs is unverified.
- Add shared healing settings to `Zovos-setup.yaml`: the worn khor'vela
  staff as cambrinth (200 mana) and the `healing`, `healme` and `vh` waggle
  sets used by `,healme` and `,healer`; `friends` is empty, so the healer
  treats nobody yet. `check_yaml.rb` now allows only reviewed keys there
  instead of an empty mapping.
- Add `Zovos-t2.yaml`: an attended T2 profile whose weapon block hunts
  standard gigantic lachmates (constructs) with a 15-weapon rotation; Light
  Thrown is trained by throwing the haralun club after the `whip` override
  proved not to teach it. Self-magic and town blocks are present but
  disabled. Installed by hand on 2026-12-01 (not yet under
  `RuntimeFiles.ps1` management).
- Add `tools/training_audit.rb`, an offline coverage/progression/TDP report
  with `EXP ALL` import, a skill-to-trainer map, a source-cited TDP pool
  model, synthetic fixtures and 21 unit tests; `validate.ps1` now runs every
  `tests/unit/*_test.rb`.
- Add `docs/training-coverage-audit.md` (skill matrix, T2 findings, Combat
  Empath concerns, TDP findings, roadmap) and `profiles/proposed/Zovos-t2.yaml`.
- Initialize Zovos's repository with a defaults-only DR-Scripts profile and
  read-only Lich state reporting.
- Add Windows discovery, offline validation and tests, explicit deployment
  previews, ownership and drift checks, and verified backup and restore.
- Configure VS Code and validation-only GitHub Actions; document the local
  runtime inventory, upstream dependencies, and attended training gates.
