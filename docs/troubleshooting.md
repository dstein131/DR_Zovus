# Troubleshooting

## Runtime or profile path unknown

Run `.\tools\discover.ps1` and check Lich's active `--scripts=...` and
`--data=...` launch options. The launcher can exist before DR-Scripts is
installed. If `scripts\profiles`, `base.yaml`, or `base-empty.yaml` is absent,
follow the [installation steps](installation.md); don't create substitute base
files. When an instance-specific Zovos profile is found, review that layout
manually before proceeding.

## PowerShell or Psych does not load

Use an approved PowerShell session that can run local scripts. Check
`Get-ExecutionPolicy -List`; if centrally managed, contact your administrator.
If all scopes are undefined and local scripts are allowed on your machine,
you can run a process scoped to `RemoteSigned`:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\validate.ps1
```

The repository YAML check passed with the
discovered Ruby, although an earlier interactive Psych probe reported a
Windows Application Control error for `date_core.so`. If it recurs, use an
approved Ruby installation with Psych or run YAML validation on the CI
runner. Point `-RubyExecutable` or local `rubyExecutable` at an approved
executable. Run
`.\tools\validate.ps1 -Check Tests` and `-Check Ruby` separately if the YAML
step is blocked.

## Lich commands do not respond

Verify Genie is attached via **Lich proxy (local)**, not Direct, with the
correct host, port, and instance. Use `,help` to display the Lich version.
If `;help` displays DragonRealms help instead, Genie likely consumed the
semicolon as its command separator. Missing `,validate` indicates the community script is not
available in the active script tree; confirm bootstrap before making
configuration changes. Empty cached state in `,zovos-status` can result from
startup, missing updates, or a parser/frontend mismatch. Compare with
[manual observation](character.md).

## Starter profile combat diagnostics

The defaults-only starter profile can pass the filename and YAML checks
while failing the combat checks. Unconfigured `weapon_training`, no
`standard` gear set, and the inherited `Small Edged` `dance_skill`
missing from `weapon_training` are expected at this stage. They mean
`combat-trainer` is not configured, not that the profile failed to load.
Do not add placeholder gear or change dance mode to silence the validator.
Verify the actual equipment and pick an intended training setup first.

## The zills play and stop over and over

`athletics` (climbing practice) and `study-art` start upstream
`performance` in the background. It finds a song by starting at the easiest
of 64 and stepping up one song per `play`/`stop play` pair while the game
says "effortlessly". That search is remembered in Lich's `song` variable,
but the Athletics block starts climbing three seconds later, the game then
refuses `PLAY`, and the search is cut short, so it resumes at every start.
A "dirtiness may affect your performance" reply also ends the search early,
on a song that is too easy.

For Zovos's worn zills at roughly 593 Performance, start with `concerto`,
not `folk`. The [zills learning chart](https://drwiki.play.net/Play_command#Song_Learning_Levels)
suggests concerto at this rank. On another Lich installation, with T2 and
other trainers stopped and the zills worn, set the same starting song in
Genie:

```text
,vars set instrument=zills
,vars set song=concerto
```

Set `instrument` first: Lich's [song helper](https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons/common.rb#L962)
clears the cached song when the instrument changes. These are per-character
Lich variables, not YAML settings. Lich saves them within five minutes or on
a normal exit. Concerto is a starting point, not a hard override: the helper
still adjusts difficulty based on the game's reply.

Verify in a safe room with clean zills: run `EXP SKILL PERFORMANCE`, play
`PLAY CONCERTO ON MY ZILLS` for several pulses, check the mindstate again,
then `STOP PLAY`. Aim for "with only the slightest hint of difficulty." If
concerto is effortless, try `concerto masterful`; if you struggle, try
`concerto halt`. Save a better song with `,vars set song=<song>`. For a full
search instead, run `,performance checksong` on its own, not while climbing.

## Conflict or interrupted write

1. Stop other writers, preserve any unexpected file and the backup/manifest
   directory separately, then run `.\tools\status.ps1`. With `DEBUG` it shows
   the last recorded, current and candidate hashes.
2. An unowned destination is never automatically adopted, even with an
   identical hash. Preserve an existing Zovos profile, compare it with the
   repo profile and review which settings should migrate. Only the operator
   decides whether to move an unowned file out of the selected target so a
   subsequent preview can show `New`. Never discard the original.
3. For changed owned files, preserve the current bytes before reconciling.
   The tools will not overwrite drift. If the operator verifies an archived
   copy matches the expected manifest hash, they may manually put those
   expected bytes back before previewing a restore. Do not edit the manifest
   just to force an overwrite.
4. Use the printed backup ID once the expected state is clean; previews show
   exactly what can be restored. A missing owned file can be restored from a
   matching backup. A new file has no preimage and no automatic uninstall.
   If a write succeeded but the manifest update failed, treat it as drift or
   unowned until inspected; the previous bytes may be in the pre-write backup.
5. If metadata is absent, corrupt, or mismatched, keep copies and reconcile
   manually. Do not start another deployment with a fresh backup directory
   just to bypass conflict detection.
