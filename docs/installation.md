# Windows installation and workflow

## Observed on this machine

Discovery on 2026-11-30 was read-only. Filesystem presence does not verify the
launch arguments, selected game instance, or whether the proxy can connect.

| Component | Observed |
|---|---|
| Lich | `C:\Ruby4Lich5\Lich5`, version 5.25.0 from `lib\version.rb`. |
| Ruby | `C:\Ruby4Lich5\current\bin\ruby.exe`, Ruby 4.0.9 (`x64-mingw-ucrt`), not on `PATH`. |
| Runtime dependencies | Ruby bundle registers `gtk3` 4.3.9, `sqlite3` 2.10.2, `rexml` 3.4.4 and `webrick` 1.9.2. Registration is not a successful load test. See the pinned Lich Gemfile for the full set. |
| Lich scripts/data | `scripts` has 12 immediate files, including `go2.lic` and `jinx.lic`. `scripts\profiles` and `scripts\custom` were absent. `data` exists; its content was not opened. No Zovos profile found in inspected locations. |
| Genie | `%LOCALAPPDATA%\Genie5\current\Genie5.exe` reports **5.0.0**, not the brief's 5.5.0. `Config` exists; `Profiles` and `Scripts` had no immediate files. |
| Git and PowerShell | Git 2.51.0.windows.1; Windows PowerShell 5.1.26100.9818. `pwsh` not found on `PATH`. |
| At discovery | DR-Scripts was not yet bootstrapped. The later training audit reviewed the installed Lich 5.25.0 and DR-Scripts files; offline inspection is not a live check. |

Do not treat these paths as defaults for another machine. The discovery tool
checks explicit config, named environment variables, the Ruby4Lich5/Genie
installer registry metadata and a small set of standard candidates. It does
not crawl personal directories. If paths differ, inspect your actual
shortcut or launch arguments (`--scripts=...`, `--data=...`) without copying
account configuration.

## Local configuration

Run `.\tools\discover.ps1`, and if not already present, copy
[`environment.example.json`](../config/environment.example.json) to
`config\environment.local.json` (ignored). Set `lichRoot` and any necessary
overrides. Use absolute drive paths with escaped backslashes in JSON and
`null` on optional paths. `rubyExecutable` can be set independently for
offline checks. `-ConfigPath` selects a different local configuration.

Deployment writes only to the conventional `scripts\custom` and
`scripts\profiles` folders under `lichRoot`. If Lich is configured to read
other paths or instance-specific profiles, do not apply until you have
confirmed this is the active destination. `--lich-root` can select a Lich
root when no local configuration is available. `genieRoot` and
`genieScriptsDir` are discovery hints, not write targets. The Ruby deployer
uses `.local\deploy` for runtime-bound state and backups; it does not use
the old PowerShell `deploymentMode`, `backupDirectory` or `logLevel` options.

## Verify the connection and bootstrap DR-Scripts

1. Confirm which Genie build you want to use and whether it offers the
   documented proxy controls.
2. Follow the [Lich installation guide](https://github.com/elanthia-online/lich-5/wiki/Documentation-for-Installing-and-Upgrading-Lich)
   and [Genie integration guide](https://github.com/GenieClient/Genie5/blob/d1373a51750437c74d3da9b1250125a33c2dc564/wiki/Lich-5-Integration.md).
   Manually start an attended DragonRealms session through Lich, then in
   Genie select **File > Connect > Lich proxy (local)** and the same game
   instance and host/port as the actual Lich launch. The upstream Genie guide
   uses `127.0.0.1:8000` as its example/default; check the runtime rather
   than assuming that port. Direct Genie login does not route through Lich.
3. Check that Genie shows game output and that `,help` reports the Lich
   version. Use the comma in Genie even if Lich's help displays commands
   with `;`: Genie uses the semicolon to chain commands by default. If
   `,help` does not report a Lich version, check the connection mode before
   continuing. Do not start a training script.
4. As the operator, follow
   [Configuring DR-Scripts with a new Lich installation](https://github.com/elanthia-online/dr-scripts/wiki/Configuring-DR%E2%80%90Scripts-with-a-new-Lich-installation).
   Read the steps before making runtime changes. Check for `base.yaml`,
   `base-empty.yaml`, and the community `validate.lic` in the active scripts
   tree. Review any existing Zovos profile before replacing it.

## Deploy, back up, and restore

Run offline validation and close both Lich and Genie. The December 3
authorization covers committing, pushing, and installing this reviewed
project change on the chosen Lich installation. It does not cover gameplay,
upstream updates, unrelated files, or overwriting unexplained local changes.

```powershell
$ruby = (Get-Content config\environment.local.json | ConvertFrom-Json).rubyExecutable
& $ruby tools\deploy.rb status
& $ruby tools\deploy.rb apply
& $ruby tools\deploy.rb status
```

`status` is read-only. `apply` backs up every affected file before writing
and verifies the installed hashes. It refuses to overwrite an unowned or
changed file by default. Use `apply --force` only after identifying and
reviewing the exact differences and explicitly approving their replacement.
Keep the backup ID and `.local\deploy` private.

If `status` lists `retire scripts/custom/zovos-loot.rb`, `apply` backs up
and removes that obsolete helper. It otherwise shadows `,zovos-loot` in
Lich. If the file is unowned or edited, deployment stops even with
`--force`; identify and preserve the conflicting file before proceeding.

To undo the latest apply with Lich and Genie closed, run
`& $ruby tools\deploy.rb rollback`. An optional backup ID must name the
latest apply. Rollback checks for live drift before restoring existing files
and removing files created by that apply. It does not start the app. Older
manual and PowerShell backups are separate and are not interpreted by this
tool. See [conflicts and interrupted writes](troubleshooting.md#conflict-or-interrupted-write).

In the next attended session, run `,zovos-status` and `,validate t2`. Follow
the [live checks](live-validation.md) before starting any training.

No CI job, VS Code task, or provider installs or updates Lich/Genie for you.
