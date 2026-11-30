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
| Current blocker | DR-Scripts is not bootstrapped in the discovered tree. Neither login nor game state was tested. |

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

Deployment only supports the conventional `custom` and `profiles` folders
under the selected Lich scripts directory. Discovery can display other paths,
but deployment refuses ambiguous or instance-specific profile layouts.
`genieRoot` and `genieScriptsDir` are discovery hints, not write targets.
The default backup is `.local\backups`; alternatively choose a private
absolute path outside the runtime and repository. Use a separate backup
location per installation. `logLevel: "DEBUG"` adds hashes; output remains
local to the invoking terminal.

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
   tree. Review any existing Zovos profile; this project's tooling does not
   adopt or overwrite it.

## Deploy, back up, and restore

Run validation, close the game and runtime, then run `.\tools\deploy.ps1`.
Review both targets and the expected states. To explicitly approve a live
write, set `deploymentMode` to `allow-apply` locally and run
`.\tools\deploy.ps1 -Apply`. Return the local mode to `preview` after applying.

- `.\tools\status.ps1`: inspect ownership and drift without writing.
- `.\tools\backup.ps1`: explicitly saves existing, clean managed files,
  prints a backup ID, and does not change runtime files.
- `.\tools\restore.ps1 -BackupId ID`: dry run; verifies the selected backup
  against its manifest. Replace `ID` with the printed ID.
- Add `-File profile` or `-File status` for a selective restore. Omit
  `-File` to restore everything actually in that backup. After reviewing the
  plan, `-Apply` plus `allow-apply` authorizes the write.
- In the next attended Genie session run `,zovos-status` and manually compare
  cached results with game state. Run `,validate`; optionally run
  `,validate verbose` to see checks. A successful YAML check does not imply
  combat readiness. See [starter profile combat diagnostics](troubleshooting.md#starter-profile-combat-diagnostics)
  before acting on validation output.

No CI job, VS Code task, or provider installs or updates Lich/Genie for you.
