# Working on Zovos

- This repository supports Zovos, an Elf Empath reported at circle 140. Combat
  Empath is the intended role, not evidence of spells, gear, ranks, or tactics.
- Inspect local code and [pinned upstream sources](../docs/upstream-reference.md)
  before introducing features. Reuse DR-Scripts, then a profile override, then
  verified shared helpers; introduce a custom Ruby script only for an unmet
  requirement. Use Genie scripts only for frontend-only behavior.
- Verify API names, signatures, state freshness, script arguments, YAML keys,
  and game commands against the installed Lich, [DR-Scripts](https://github.com/elanthia-online/dr-scripts),
  [Lich 5](https://github.com/elanthia-online/lich-5), [Genie5](https://github.com/GenieClient/Genie5),
  and current game documentation. Record references and version differences.
- Use clear Ruby names, two spaces, `.lic` for Lich entry points, and
  `zovos-` prefixes for project entry points. Keep reusable code character
  neutral. Use two spaces in YAML; preserve exact character case and `.yaml`
  suffix; keep character-only settings under `profiles/`.
- Use existing state APIs rather than copying parsers. Mock runtime boundaries
  and use synthetic or explicitly sanitized fixtures. Verify parsing only with
  representative outputs. No offline test may connect to DragonRealms.
- Automation is attended only, subject to the DragonRealms scripting policy.
  Stop on unexpected game state, shock, injury/bleeding, combat, missing
  equipment, disconnect, or uncertain responses. Require verified
  preconditions and postconditions, bounded waits and retries, and predictable
  cancellation and cleanup. Do not hide errors or attempt speculative recovery.
- Do not enable combat or spellcasting before the character baseline and
  exact setup are validated. Irreversible actions, purchases, transfers,
  discarded gear, and significant configuration changes require approval.
- Never store credentials, account/session data, full logs, runtime copies,
  or local path configuration in Git. Log summaries locally, not secrets.
- Preserve upstream files. Preview changes; never deploy, run gameplay,
  update a runtime, or push Git changes without explicit approval. Treat
  unowned files and drift as conflicts, not as permission to overwrite.
- Update documentation and tests when behavior changes. Separate upstream
  source verification, offline tests, and attended in-game verification.
