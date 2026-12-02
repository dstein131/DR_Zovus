# DragonRealms: Zovos

Version-controlled configuration and attended scripting for Zovos, an Elf
Empath at circle 140 training as a Combat Empath. This checkout contains the
starter DR-Scripts profile, the `t2` suffix profile that runs an attended
construct hunt, a read-only Lich status script, an offline training-coverage
audit tool, and Windows tools for previewing, installing, and recovering
repository-owned files. Automation runs only when the operator starts
`,t2 t2` and stays present; see the
[training coverage audit](docs/training-coverage-audit.md).

## Get started

Requires Windows PowerShell 5.1 or PowerShell 7 on Windows, Git, and Ruby with
Psych and Minitest for development checks. Lich 5 and Genie are required only
for an in-game session; DR-Scripts must be bootstrapped before deployment.
See [installation and connection](docs/installation.md) for what was detected
and what still needs confirmation.

```powershell
.\tools\discover.ps1
# Only if environment.local.json is absent:
# Copy-Item .\config\environment.example.json .\config\environment.local.json
# Confirm the paths in the local config.
.\tools\validate.ps1
.\tools\deploy.ps1
```

In VS Code, install the recommended extensions if useful and use **Tasks: Run
Task**. Tasks do not run on save or start the game. If the Ruby check fails
before YAML loading, see [troubleshooting](docs/troubleshooting.md).

## What goes where

| Area | Purpose |
|---|---|
| [`profiles/`](profiles/) | `Zovos-setup.yaml` (shared settings every script reads: the worn cambrinth staff, the healing spell sets for `,healme` and `,healer`, and the Guardian Spirit buff for every hunt) and `Zovos-t2.yaml` (the attended hunt profile, loaded with `,t2 t2`). `proposed/` holds candidate changes that are never deployed. |
| [`scripts/custom/`](scripts/custom/) | `zovos-status.lic` maps to Lich's `scripts\custom\zovos-status.lic`. Manually type `,zovos-status` in Genie after setup. It sends no commands to the game. `zovos-titles.lic` remembers your titles across every category so you can search them and choose one by name (`,zovos-titles scan`, `find <text>`, `pre <title>`); it is copied in by hand, not by `deploy.ps1`. |
| [`character/`](character/) | Reported baseline and private snapshots (ignored by Git). `ruby tools/training_audit.rb import` builds one from pasted `EXP ALL` output. |
| [`config/`](config/), [`tools/`](tools/) | Machine-local configuration, discovery, validation, managed-file operations, and the offline `training_audit.rb` coverage/TDP report. |
| [`tests/`](tests/), [CI](.github/workflows/validate.yml) | Ruby syntax, mocked Lich state, YAML, and Windows filesystem fixture tests. No game connection or deployment. |
| [`.vscode/`](.vscode/), [Copilot instructions](.github/copilot-instructions.md) | Editor settings, explicit tasks, and contributor guidance. |

Genie remains the frontend, Lich owns scripting and state, and DR-Scripts owns
community functionality. There are no Genie runtime artifacts or local
frameworks to install. See the [architecture](docs/architecture.md) and
[pinned upstream references](docs/upstream-reference.md).

## Deploy and recover

Run `.\tools\deploy.ps1` and inspect both targets before any apply. A live
write requires the local `deploymentMode` to be `allow-apply` **and** the
`-Apply` flag. No operation adopts an existing profile or script, deletes
runtime files, or replaces community code. Close Lich and Genie before
applying a reviewed change; other tools and editors do not honor the
deployment lock.

```powershell
.\tools\status.ps1
.\tools\backup.ps1                    # Explicitly writes a local backup, not the runtime
.\tools\restore.ps1 -BackupId ID      # Preview; substitute the displayed backup ID
```

See [installation](docs/installation.md#deploy-back-up-and-restore) for
selective restore and [troubleshooting](docs/troubleshooting.md) for conflicts.
Keep deployment metadata and backups private. Do not copy application trees,
credentials, account databases, session data, or full game logs into Git.

## Next milestone

Confirm the Genie-to-Lich connection, bootstrap DR-Scripts as the operator,
and collect the [character baseline](docs/character.md). Then run `,validate`
in Genie on the deployed profile. Use the [Combat Empath rules](docs/combat-empath.md),
[training plan](docs/training-plan.md), and [backlog](docs/roadmap.md) before
introducing any active settings. Follow the
[DragonRealms scripting policy](https://elanthipedia.play.net/Policy:Scripting_policy)
and remain present and responsive.
