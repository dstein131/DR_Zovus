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
$ruby = (Get-Content config\environment.local.json | ConvertFrom-Json).rubyExecutable
& $ruby tools\deploy.rb status
```

In VS Code, install the recommended extensions if useful and use **Tasks: Run
Task**. Tasks do not run on save or start the game. If the Ruby check fails
before YAML loading, see [troubleshooting](docs/troubleshooting.md).

## What goes where

| Area | Purpose |
|---|---|
| [`profiles/`](profiles/) | Shared setup, T2 and its signature overlay, the experimental defensive trial, community plant, and stationary guild and magic profiles. `policy/Zovos-training.yaml` is offline only. |
| [`scripts/custom/`](scripts/custom/) | `zovos-status` reads cached state without sending commands. `zovos-titles` searches titles. `zovos-train` records blocks, bounds town trainers, and backs off unproductive blocks. `zovos-guardian` monitors hunts. `zovos-stop` requests orderly shutdown. `zovos-stay` is a separate, stationary magic and Performance trial. |
| [`character/`](character/) | Reported baseline and private snapshots (ignored by Git). `ruby tools/training_audit.rb import` builds one from pasted `EXP ALL` output. |
| [`config/`](config/), [`tools/`](tools/) | Machine-local configuration, discovery, validation, managed deployment, and offline training audits: `report`, `plan`, `titles`, `blocks`, and `schedule`. |
| [`tests/`](tests/), [CI](.github/workflows/validate.yml) | Ruby syntax, mocked Lich state, YAML, and Windows filesystem fixture tests. No game connection or deployment. |
| [`.vscode/`](.vscode/), [Copilot instructions](.github/copilot-instructions.md) | Editor settings, explicit tasks, and contributor guidance. |

See the [attended Empath workflows](docs/empath-workflows.md) for community
plant preflight, separate guild and magic-only modes, and the opt-in Rage
tattoo integration.
See the [loot maintenance guide](docs/loot-maintenance.md) for the T2
encumbrance guard, attended box clearance, and verified teller deposits.

Genie remains the frontend, Lich owns scripting and state, and DR-Scripts owns
community functionality. There are no Genie runtime artifacts or local
frameworks to install. See the [architecture](docs/architecture.md) and
[pinned upstream references](docs/upstream-reference.md).

## Training plan and reports

The goals live in [`profiles/policy/Zovos-training.yaml`](profiles/policy/Zovos-training.yaml):
Empathy for the next circle, Parry Ability as the priority defense, Chain
Armor as the primary armor, and flamberge → quarterstaff → akabo as the
signature weapons. Small Blunt stays in the full rotation. Edit the policy
to change a goal; the reports follow it. Ranks always come from a snapshot.

```powershell
$ruby = (Get-Content config\environment.local.json | ConvertFrom-Json).rubyExecutable
& $ruby tools\training_audit.rb plan --snapshot character\snapshots\<stamp>.yaml `
    --profile profiles\Zovos-setup.yaml --profile profiles\Zovos-t2.yaml `
    --policy profiles\policy\Zovos-training.yaml
& $ruby tools\training_audit.rb titles --snapshot character\snapshots\<stamp>.yaml --policy profiles\policy\Zovos-training.yaml
& $ruby tools\training_audit.rb blocks
& $ruby tools\training_audit.rb blocks --log .local\zovos-train-Zovos.jsonl
& $ruby tools\training_audit.rb schedule --profile profiles\Zovos-t2.yaml --hours 12 --worst-case
```

`plan` puts every skill in one of six classes, lists what to emphasize and
why, and checks the armor and weapon goals and the T2 schedule. `blocks`
reads the log in the configured `lichDataDir` or an explicit offline copy.
See the [43-block findings and supervised comparisons](docs/training-plan.md#december-4-operating-plan-what-the-43-blocks-actually-showed)
before changing a trainer, healing workflow or hunting ground.
`schedule` estimates rotation timing, not learning or live safety. See the
[training coverage audit](docs/training-coverage-audit.md) for the measured
baseline and the
[live-validation checklist](docs/live-validation.md).

## Deploy and recover

Close Lich and Genie, run `status`, and review the project-owned targets
before approving `apply`. No upstream files are changed. Rollback restores
the previous files and removes only new files introduced by that deployment
if they still match the installed hashes.

```powershell
& $ruby tools\deploy.rb status
# After review and approval:
& $ruby tools\deploy.rb apply
# To undo the latest apply instead:
& $ruby tools\deploy.rb rollback
```

See [installation](docs/installation.md#deploy-back-up-and-restore) for
backup details and [troubleshooting](docs/troubleshooting.md) for conflicts.
Keep deployment metadata and backups private. Do not copy application trees,
credentials, account databases, session data, or full game logs into Git.

## Next milestone

In Genie, run `,validate t2` and verify the
[live-validation checklist](docs/live-validation.md) before starting
`,t2 t2`. Use `,zovos-stop` for an orderly stop; `,kill t2` is an
emergency stop, not an exit route. Follow the
[DragonRealms scripting policy](https://elanthipedia.play.net/Policy:Scripting_policy)
and remain present and responsive.
