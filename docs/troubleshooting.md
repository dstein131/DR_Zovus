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

## T2 repeats the fallback hunt with a capture error

If the log says `undefined method 'capture_command'` or `Running Lich lacks
the bounded capture API`, the loot preflight could not inspect the backpack
or encumbrance. It did not start a hunt. Stop T2 with `,zovos-stop` if it
is still repeating. Exit **both** Lich and Genie and relaunch; reconnecting
Genie to the same Lich process does not reload Ruby code. In the observed
case, Lich had started before its on-disk update to 5.25.1, which provides
the required API. The guard now stops T2 rather than repeatedly launching
the fallback on a process that lacks it.

While attending in a clear, mapped room with no roundtime, run `,zovos-loot`
and confirm the report completes and finds nothing due. Then use `,t2 t2`.
Watch for `Before hunt:` followed by `hunting-buddy` starting. If a room,
burden, or box check blocks the hunt instead, see [loot maintenance](loot-maintenance.md#start-maintenance-and-clear-the-backlog);
do not bypass the guard.

T2 does not continuously train Empathy: the health walk is due below
25/34 and at least 30 minutes after its last run ended. When the primary
hunt is due it has first pick, then Empathy has first pick of the town
blocks. Check `EXP SKILL EMPATHY` and `,zovos-train report` for learning
and the last walk rather than relying on T2's `Completed` line.

## Starter profile combat diagnostics

If `hunting-buddy` prints `Could not find gear set 'standard'` just after
`Returning to safe room`, it failed to restore the configured armor and
shield. Check `LOOK` and `INVENTORY COMBAT` before starting anything else.
Zovos's shared profile now provides the existing `standard` set for that
return. A bare `,hunting-buddy` does **not** select the scuttler profile
and can run restock even with no hunt queued. See the
[scuttler checklist](live-validation.md#crauyarin-scuttler-defense-trial);
both scheduled hunts require `scuttler_hunt_enabled: true` in Zovos-def.yaml.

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

1. Close the runtime and other writers. Preserve unexpected files and the
   local deployment metadata separately, then run `ruby tools\deploy.rb status`.
2. `unowned` or `drift` means the runtime bytes differ and are not a known
   installed revision. Compare with the last known source and decide which
   changes to keep. Never discard an unexplained difference.
3. If an apply was interrupted, `status` prints the latest backup ID.
   `rollback` accepts only files matching their pre-apply or installed hashes
   and refuses unexpected bytes before modifying any file. Do not start a
   new apply over an unresolved one.
4. If metadata is absent, damaged, or for another installation, reconcile
   from private copies. Do not edit deployment state to bypass a conflict.
