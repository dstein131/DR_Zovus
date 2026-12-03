# Changelog

## Unreleased

- Fix T2 starving the hunt: with the town blocks first, a 7-hour session ran
  74 town blocks and no hunt, Warding or Utility block. The hunt is now the
  first block, gated by Small Blunt with a 25-minute cooldown, and the two
  art gallery blocks take turns on 50-minute cooldowns. Document the
  `performance` song search that floods `play`/`stop play`.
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
