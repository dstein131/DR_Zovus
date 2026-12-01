# Zovos character baseline

The [starter baseline](../character/baseline/zovos.yaml) records user-reported
facts, not a live in-game snapshot. Zovos was active in May 2024 and recently
reactivated. No legacy profile was found in the scoped filesystem discovery;
it could still exist elsewhere. Never infer abilities or equipment from
guild or circle.

## Attended collection in Genie

Start in a known safe place with other scripts stopped. Capture the date and
game instance, and verify you are looking at Zovos. Record the values you
observe, not the entire transcript. If a command fails or its output is
unclear, record `null` and the reason rather than substituting a guess.

| Collect | Source / what to record |
|---|---|
| Identity, circle, race, guild, attributes, TDPs | [`INFO`](https://elanthipedia.play.net/Info_command) and `INFO /CONCENTRATION`. Record current and maximum concentration when displayed. |
| Ranks, progress to next rank and learning states | `EXP ALL 0` (the read-only query used by Lich's DRInfomon startup parser); Lich status can supplement it. Do not use any experience switching commands. |
| Known spells and open spell slots | [`SPELLS`](https://elanthipedia.play.net/Spells_command); record exact spell names. Don't prepare or cast to infer capacity. |
| Active spells and resources | Compare observed Lich XML cache and the active spell/resource displays, if present. Record unknown when the client has not populated a value. Spell preparation or sustained mana limits require a separate controlled check. |
| Wounds, bleeding, health | [`HEALTH`](https://elanthipedia.play.net/Health_command) and the resource displays. Record wounds and blood loss separately. |
| Inventory and gear | [`INVENTORY`](https://elanthipedia.play.net/Inventory_command) and `INVENTORY LIST`. Note equipped/held items, roles, containers and documented properties. Unconfirmed properties stay unknown. |
| Location and engagement | [`LOOK`](https://elanthipedia.play.net/Look_command) in a safe room. Review current stream, room and status indicators for engagement, posture or stuns. Absence of a message is not proof of disengagement. |
| Advancement and specialization | Compare output from INFO/EXP/SPELLS to the [Empath skill requirements](https://elanthipedia.play.net/Empath). Record crafting disciplines, known tactics and Guardian Spirit ability only when confirmed. |

Without a working Lich connection, use the manual sources above and leave
unavailable fields unknown. In Genie connected through Lich, `,zovos-status` provides a second
read-only view. It does not report wounds, bleeding, TDPs, inventory, combat
readiness or spell caps. The script sends no game queries and its cache can
lag or contain defaults. Use manual observations for decisions.

Copy the [snapshot template](../character/baseline/snapshot.example.yaml)
into [`character/snapshots/`](../character/snapshots/) under a UTC timestamped
filename, or import a pasted `EXP ALL` (include the
`Time Development Points` line) with
`ruby tools/training_audit.rb import --exp-all exp.txt --character Zovos --captured-utc <ISO-8601Z> --output character/snapshots/<stamp>.yaml`.
Two snapshots can then be compared with `ruby tools/training_audit.rb report --before … --after …`.
Keep raw logs, third-party player details, and account data out of
this repository. Mark sources and evidence explicitly; distinguish observed
facts, user reports, and unknowns. Review the completed snapshot before
adding derived character settings.
