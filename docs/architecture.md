# Architecture

| Layer | Responsibility |
|---|---|
| Genie 5 | Display and native conveniences. No Genie script or config is shipped. |
| Lich 5 | Proxy, script lifecycle, XML state, DragonRealms parser, and community distribution. |
| DR-Scripts | Community profile loading, helpers and gameplay scripts. Remains updater-owned. |
| This repository | Zovos configuration, one cached-state reporter, the offline `training_audit.rb` coverage report, offline project tooling, and documentation. |

`zovos-status.lic` reads the Lich cache after DRInfomon startup. It does not
send commands, launch another script, sleep, mutate user settings, or persist
data. It reports identity, attributes, room name, observed resource pairs,
known/active spell names and observed skill ranks/mindstates. Empty lists may
mean unpopulated state; even a ready cache is neither complete nor atomic.
When the observed character or room changes during collection the script
discards its summary. The status script is not a combat readiness check.

## Runtime file ownership

The PowerShell tools select from exactly two repository-relative paths
(`Zovos-setup.yaml` and `zovos-status.lic`); `Zovos-t2.yaml` is not yet a
managed file and was installed by hand (see the
[coverage audit](training-coverage-audit.md#2-repository-audit-findings)).
No arbitrary source or destination entries from JSON are executable.
Explicit runtime overrides must match Lich's documented layout. The tool
refuses suspected instance-specific profiles, naming collisions and reparse
points. The local deployment manifest binds the target paths and records the
last verified SHA-256 per managed file. An existing unowned file is a
conflict even if its bytes match the source.

Write operations serialize against the same backup directory. A staged copy
is hashed; the destination hash is checked again before each same-directory
placement or replacement, and the result is verified before updating its
manifest. Pre-write backups contain the previous bytes of changed, existing
files. A standalone backup can save both owned files. Restoring a historical
version makes that version the current managed hash; it does not edit the
repository source. Restore does not delete files newer than a backup.

This is **not** an all-files transaction or protection from concurrent
uncooperative runtime writes. Stop Lich/Genie and other writers first, use a
single backup root per target, and check status after an interruption.
Backups themselves are local and trusted, not signed. See
[recovery](troubleshooting.md#conflict-or-interrupted-write).

## Verification levels

CI checks syntax, the intentionally empty profile, PowerShell configuration
and hygiene, Ruby unit tests with mocked Lich APIs, and managed file operations
against temporary Windows folders. No test logs in. Connection behavior,
parser freshness, profile selection, `;validate` output and Genie UI display
need attended in-game verification.
