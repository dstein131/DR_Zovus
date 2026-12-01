# Changelog

## Unreleased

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
