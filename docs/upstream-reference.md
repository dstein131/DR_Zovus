# Upstream reference

Source review: 2026-11-30. These are inspection pins, not deployment targets. A script present in an upstream tree is **not** known to be installed, loaded, or suitable for Zovos. Local discovery identified Lich **5.25.0**, Ruby **4.0.9**, and Genie **5.0.0**; the reported Genie **5.5.0** was not confirmed. No active DragonRealms session, community setup, or live behavior was confirmed.

| Source | Inspected revision |
| --- | --- |
| [Elanthia Online DR-Scripts](https://github.com/elanthia-online/dr-scripts/commit/3f9f78a1f35de268f808110c71dda57953e6de80) | `3f9f78a1f35de268f808110c71dda57953e6de80` |
| [Lich 5](https://github.com/elanthia-online/lich-5/commit/a67fe48358cfb6142a3816fd0d254aee09b0e485) | `a67fe48358cfb6142a3816fd0d254aee09b0e485` (source declares `5.25.0`; [release tag](https://github.com/elanthia-online/lich-5/releases/tag/v5.25.0) is a separate reference) |
| [Genie 5](https://github.com/GenieClient/Genie5/commit/d1373a51750437c74d3da9b1250125a33c2dc564) | `d1373a51750437c74d3da9b1250125a33c2dc564` (`v5.0.1-beta.5` preparation); [v5.0.0 settings][genie-stable-settings] separately checked at `45c68635fe07d9160d72ada27c8a30e3c063e8e3` |
| [DR-Scripts wiki](https://github.com/elanthia-online/dr-scripts/wiki) | `63df606e5a9f32c7ec7b1e10c11f9590986cee11` in `https://github.com/elanthia-online/dr-scripts.wiki.git`; inspected git blobs directly because Windows checkout failed |
| [Elanthia Online Core Scripts](https://github.com/elanthia-online/scripts/commit/d862c121b90badfc2ea9bd0a63a1c9cb4d8b60d6) | `d862c121b90badfc2ea9bd0a63a1c9cb4d8b60d6` for `go2` |
| [Elanthipedia](https://elanthipedia.play.net/) | [Lich script repository, revision 694372](https://drwiki3.play.net/index.php?title=Lich_script_repository&oldid=694372); game-mechanics references are in [Combat Empath](combat-empath.md) |

Use the [Lich installation guide](https://github.com/elanthia-online/lich-5/wiki/Documentation-for-Installing-and-Upgrading-Lich) for provisioning and the [DR-Scripts wiki](https://github.com/elanthia-online/dr-scripts/wiki) and [Elanthipedia index](https://drwiki3.play.net/Lich_script_repository) for discovery; use pinned implementation and the actual installed versions to resolve contradictions. For example, the DR setup wiki still mentions `roomnumbers`, but the pinned [`dependency.lic`][dependency] warns that it was superseded by core.

For local source inspection, clone into a separate scratch directory outside
this repository. Use a no-checkout clone and `git show REVISION:REPO_PATH`
when examining wiki pages with Windows-incompatible filenames. Do not copy
upstream trees into this repo or run inspected scripts as part of research.

## Runtime and integration

- [`lich.rbw`][entry] is the Ruby entry point. Lich manages authentication/session transport, frontend I/O, script execution and shared state. [`gameloader.rb`][loader] selects DragonRealms from the incoming game ID and loads DR support, including the DR parser/monitor and DR map. [Core startup][startup] issues its own initialization queries (including `info`, experience loading and `ability`); those are Lich's behavior, **not** intended behavior of the project's no-commands status script.
- [`version.rb`][version] requires Ruby 4.0 or newer and recommends 4.0.9; [`Gemfile`][gems] separates developer/test gems from runtime dependencies, including SQLite (`sqlite3`), XML parsing (`ox`/`rexml`), and YAML. GTK (`gtk3`) is separately grouped; `win32ole` is Windows-specific. The [bootstrap][init] has native SQLite and GUI-loading logic. The Gemfile is not an inventory of locally installed gems, and the discovered versions do not prove the configured Genie launch selects that Ruby executable.
- Lich's [path defaults][constants] are relative to its entry point, e.g. `SCRIPT_DIR`, `DATA_DIR`, `TEMP_DIR`, and `LOG_DIR`; bootstrap options can affect resolved paths. Community scripts go under the active `SCRIPT_DIR`, with repository-owned `.lic` files in `SCRIPT_DIR\custom`. [`Script.__find_script_file`][script] prefers custom scripts over root matches. Use a unique basename such as `zovos-status`; do not put a replacement copy of a curated script in `custom`.
- Genie is a frontend, not the Ruby execution host. The pinned [Genie integration][genie] documents **Lich proxy (local)**, default `127.0.0.1:8000`. Both [upstream][genie-settings] and [v5.0.0][genie-stable-settings] settings references describe opt-in `lichautolaunch`, executable/path options `lichruby` and `lichpath`, additional `lichargs`, and `lichdebug`. [Lich's Genie frontend adapter][genie-adapter] confirms Genie support. The DR wiki's [Genie page](https://github.com/elanthia-online/dr-scripts/wiki/Genie) links to Genie **4** installation/settings; prefer the actual installed version's names. Verify the saved connection mode, executable paths and port locally. Direct SGE by itself does not demonstrate a working Lich connection. Genie-native scripts/config are only justified for frontend-specific requirements.
- Examples below use the usual Lich `;` prefix, not Genie-native script syntax. Lich [`Script`][script] provides `Script.current`, `Script.running`, `Script.running?`, `Script.start` and `Script.run`; the latter starts and waits. The [command registry][builtins] handles `;list`, `;pause <name>`, `;unpause <name>`, and `;kill <name>`; use exact names and confirm children have stopped. [Global definitions][globals] expose `before_dying` for cleanup. Stopping a script is not the same as stopping an in-game action already submitted or escaping combat. Do not autostart repository gameplay or run two scripts that own the same movement, combat, hands, or casting state.
- `respond`/`echo` are user-visible Lich output, not game commands. Core `Lich.log` feeds startup/runtime diagnostics (`TEMP_DIR\debug-*.log` per [bootstrap][init]); separate [contextual `Log.out`][log] filters script debug messages and can enable them through `--debug`. This is not a guarantee every community script accepts that flag. Repository diagnostics should identify operation, outcome, severity and stop reason without dumping character/account data. Debug/transcript files are local, not fixtures without redaction.
- First-session provisioning and maps are upstream responsibilities; consult the [DR setup guide](https://github.com/elanthia-online/dr-scripts/wiki/Configuring-DR%E2%80%90Scripts-with-a-new-Lich-installation). `dr-scripts_install.lic` is [retired][install-retired]. [`lib/update.rb`][updater] and [ScriptSync][sync] distinguish upstream core updates (`;lich5-update --update`) from script sync (`;lich5-update --sync=dr-scripts` or `--sync=scripts`) and targeted updates (`;lich5-update --script=dr-scripts:<name>`). DR sync tracks root `.lic` files plus shipped base profiles and base data; Core Scripts uses a default/explicit tracking list including `go2`. These operations write runtime files and follow upstream channels, not these documentation pins. Do not run them as validation or from project deployment automation.

## Read-only state versus command helpers

| Area | Source-backed interface | Boundary |
| --- | --- | --- |
| Identity, attributes, resources | [`DRStats`][stats]: `name`, `race`, `guild`, `circle`, attributes such as `strength`, `tdps`, `encumbrance`, `balance`, `health`, `mana`, `fatigue`, `spirit`, `concentration` | Identity/stats depend on prior parsing; some values default to zero. `fatigue` reads `XMLData.stamina`, distinct from the `DRStats.stamina` attribute. Current percentage-style meters are not absolute resource capacity. |
| Skill tracking | [`DRSkill`][skill]: `list`, `find_skill(name)`, `getrank`, `getpercent`, `getxp`, `getmodrank`, `gained_skills`; [`DRExpMonitor`][xp] powers core `;display exp-status` and gain/inline toggles | Rank progress is not learning state; field learning is shown on a 0–34 scale. Missing records return zero in the numeric getters; use `find_skill`/`list` before interpreting a zero. Session baselines are not historical snapshots. |
| Spells | [`DRSpells`][spells]: `known_spells`, `known_feats`, `active_spells` | Known spell/feat hashes are populated by observed output; active spells come from `XMLData.dr_active_spells`. Empty or stale caches do not prove absence; use a fresh, manual `SPELLS`/`PERCEIVE SELF` comparison when necessary. |
| Condition and healing | [Global predicates][globals] including `checkstunned`, `checkstanding`, `checkbleeding`, `checkdead`; [`DRCH`][healing] handles wound/bleeder parsing | Passive indicators are not a full injury diagnosis. `DRCH.check_health` collects game output by sending a command; `parse_health_lines` processes captured lines. Neither automatic refresh nor recovery belongs in no-commands status. |
| Inventory and equipment | [`GameObj`][objects] tracks `inv`, `left_hand`, `right_hand`, `npcs`, `pcs`, `loot`; [`DRCI`][items] has item helpers; [`EquipmentManager`][equipment] handles gear operations such as `wear_equipment_set?` | Registries reflect what the stream has observed; they are not a complete nested inventory. Read cached values without editing them. Equip, stow, and some inspection helpers issue game commands; distinguish them from getters. |
| Room, mapping, travel | [`DRRoom`][room] reads title/exits/NPCs; [`Map.current`][map] resolves current DR map room; [`DRCT.walk_to`][travel] delegates to `go2` | Room title, Lich map ID, and game room ID are not interchangeable. `Map.current` may not resolve; `walk_to` and `go2` move the character. Verify arrival independently. |
| Shared helpers | [DragonRealms commons][commons]: [`DRC.bput`][common] sends a command and matches responses; `DRC.verify_script` checks dependencies; [`DRCA`][arcana] for spell work, [`DRCC`][craft] for crafting, [`DRCM`][money] for currency, and [`DRCT`][travel] for travel/retreat | Reuse before writing wrappers. Do not equate a sent command, matched line, or child exit with success. Callers must verify relevant postconditions and cancellation behavior against the installed version. |

Recommended discovery boundary: manually inspect [INFO (stats, TDPs, concentration)](https://elanthipedia.play.net/index.php?title=Info_command&oldid=461729), [EXPERIENCE CIRCLE and EXPERIENCE syntax](https://elanthipedia.play.net/Experience_command), [SPELLS (known spells and open slots)](https://elanthipedia.play.net/index.php?title=Spells_command&oldid=670640), [HEALTH (vitality, wounds, bleeding)](https://elanthipedia.play.net/index.php?title=Health_command&oldid=543811), and [INVENTORY / INVENTORY HELD](https://elanthipedia.play.net/Inventory_command). Plain `EXP` can omit skills with no field experience; pinned [Lich startup][startup] uses `EXP ALL 0` to load skills. `INVENTORY LIST` is recursive and can impose roundtime. `;zovos-status` only reads cached state; it neither runs those commands nor promises a complete or fresh census.

## Profiles and validation

[`SetupFiles`][setup] and [`SettingsTransformer`][transform] are authoritative at this Lich pin; [`dependency.lic`][dependency] no longer owns profile loading. Its version check is Lich `>= 5.23.0` at this DR-Scripts pin. In the usual `SCRIPT_DIR\profiles`, the order is:

1. Shipped [`base.yaml`][base], then [`base-empty.yaml`][base-empty].
2. `include-<suffix>.yaml` from selected character files' `include` lists; nested dependencies load before their including file, repeated visits are skipped.
3. `<Character>-setup.yaml`, then distinct `<Character>-<suffix>.yaml` entries in requested order for consumers that pass suffixes to `get_settings`.
4. DR-specific [transformations][dr-settings], including spell enrichment from base spell data, loot list composition, certain UserVars fallbacks and hometown-based room values.

The merge is **top-level replacement**, not a recursive merge of nested maps/lists. `union_keys` is the explicit exception where both values are arrays; it preserves unique entries from both. YAML anchors are a within-file YAML feature, not cross-file inheritance. The loader can choose `DATA_DIR\<game>` if it contains **all three** of `base.yaml`, `base-empty.yaml`, and the character setup file. The pinned validator instead enumerates `SCRIPT_DIR\profiles`, so verify the resolved profile directory before relying on its output. `get_data` loads `base-<type>.yaml` under `SCRIPT_DIR\data`, with `data\custom` taking precedence by basename. Current runtime parsing uses `YAML.unsafe_load`: use trusted files only.

`Zovos-setup.yaml` holds the shared spell, cambrinth, textbook and
daily-box settings. It is not a kill switch; [`base.yaml`][base] still
supplies defaults. The [generic Empath sample][empath-sample] and the
[Rizzoli setup][rizzoli]/[backtraining][rizzoli-back] examples illustrate
supported settings and profiles, not Zovos's spells, gear or safe rooms.

In the installed Lich 5.25.0 and DR-Scripts inspected for the December 3
changes:

- `t2.lic` restarts scanning after the first child returns and only
  applies an ordinary cooldown to a single skill key. `$T2.shutdown`
  is checked between blocks, not during the child.
- `hunting-buddy.lic` loads and queues hunts from each suffix, appends the
  hunt's suffix to combat-trainer args if missing, and restores the
  equipment set from its own settings after returning. `$HUNTING_BUDDY.stop_hunting`
  requests orderly cleanup; a forced kill is not an exit route.
- `magic-training.lic`, `first-aid.lic` and `locksmithing.lic` call
  `get_settings` without a suffix. The last uses `training_box_list` for
  daily trainers and only enters the live-box branch with `pick_live_boxes`
  enabled. The installed daily trainer loop enumerates matching boxes
  by ordinal, so one selector covers both identical trainers.
- The installed `DRCA.cast_spell?` accepts the pre-prep, post-prep,
  pre-cast and post-cast lifecycle hook. `check_discern` can fall back to
  one mana on an unrecognized result; the stationary trial refuses that
  fallback rather than treating it as confirmation.

Offline YAML parsing checks structure only. In an explicitly approved, attended Lich session with the actual DR bundle available, `;validate` or `;validate verbose` checks file naming, syntax, many resolved settings, curated-script shadows and unknown keys; applicable `hunting_file_list` entries are also checked. The pinned [`validate.lic`][validate] passes flex suffix arguments to `get_settings`; the [validator wiki](https://github.com/elanthia-online/dr-scripts/wiki/Validate-Settings) describes this form. Warnings for unconfigured workflows are not evidence of readiness. A clean validation result cannot establish creature classification, equipment availability, live resource limits, or safe exits.

## Capability matrix

Invocation is a reference to inspected upstream syntax, **not authorization or a test sequence**. Unless noted, scripts are in DR-Scripts at the pin above and require a working Lich DR runtime plus whichever scripts/data/helpers their chosen config uses. The prerequisite column lists the main settings and dependencies for evaluation, not an exhaustive dependency list.

| Capability | Verified owner and invocation | Configuration and prerequisites | Limits, conflicts, and project decision |
| --- | --- | --- | --- |
| Navigation | Core Scripts [`go2`][go2], `;go2 help`, `;go2 <room ID or target>`; `--max-stuck=<seconds>` / `--max-restarts=<N>` at this pin | DR map and matching room IDs; script header requires Lich ≥ 5.12.0; go2 settings are not DR YAML | Live movement, dynamic paths, possible travel costs; retry limits default to unlimited unless configured. Use it, do not build a map mover. No concurrent navigator; verify destination and stop reason. |
| Hunt orchestration | [`hunting-buddy`][hb], `;hunting-buddy [suffix]` | `hunting_info` or configured `hunting_file_list`, hunting/town data, map, `combat-trainer`, chosen before/during/after hooks | Picks rooms and starts live combat plus hooks. Mindstates, duration and box stops do not validate safety. Verify child shutdown and do not stack with another supervisor. |
| Combat, defense, weapon rotation/backtraining | [`combat-trainer`][ct], `;combat-trainer [d#] [r#] [construct] [undead] [innocence] [debug] [suffix]` | Reviewed `weapon_training`, `gear`, `gear_sets`, training configuration, sets/containers, target class, defense viability; `d#` is dance threshold, `r#` is range/retreat threshold | `construct` bypasses an offense gate; `undead` tests active Absolution, not target classification. Upstream rotation; separate main/back profiles only after real ranks and kit. Exclusive combat/casting/hands ownership. |
| General survival/lore and Empathy | [`crossing-training`][crossing], `;crossing-training [suffix]` | `crossing_training`, `hometown`, appropriate `training_rooms`/`safe_room`, selected skill settings and child scripts; Empathy walking uses town `perceive_health_rooms` with a script rank gate | Can move and cast; locality and activity support vary. Inspect enabled actions rather than treating it as idle background. Reuse for confirmed skills. |
| Activity selection | [`t2`][t2], `;t2 [nodelay] [suffix]`; [`training-manager`][manager], `;training-manager [skip]` | T2 `training_list` maps skills and start thresholds to child scripts; manager uses hometown, `training_manager_hunting_priority` and other routine settings | T2 has child ownership and shutdown hooks (base defaults include `gosafe` and `sell-loot`; Zovos clears these). The manager is not used. Prove each activity manually first. |
| Magic practice | [`magic-training`][magic], `;magic-training [minutes] [comma-separated skills]` | `training_spells` (fallback `magic_training`), `magic_training_room`, actual spellbook, mana, concentration and tools; parser accepts Augmentation, Warding, Utility, Sorcery overrides | Not a TM/Debilitation target trainer. Can move and cast; mutually exclusive with buffs/healing/combat using the same cast slot or cyclic. Configure, no replacement. |
| Spell preparation / buff sets | [`cast`][cast], `;cast <abbrev> [mana] [target]` plus script options; [`buff`][buff], `;buff [set-name]`, `;buff list` and `;buff set=<set-name>` to inspect; also `force`/`strict` options | `cast` uses spell data and optional per-spell settings; `buff` uses `waggle_sets`, `default` when no set selected, and mana/concentration thresholds | `Waggle` is the Ruby class in `buff.lic`, not a standalone DR-Scripts entry. Do not assume `;waggle` resolves. No `strict` for first trials; it keeps trying to stick buffs. Verify effect and expiry. |
| Self-healing | [`healme`][healme], `;healme` (also `debug`, keep list, severity threshold) | `waggle_sets.healme` or `empath_healing`, known healing spells and sufficient resources; combat trainer has separate `empath_healing` logic | Active casts/healing, not read-only. No concurrent heal/cast workflows. Reuse after testing actual availability; keep diagnosis/reporting separate. |
| Healing others / links | [`healer`][healer], `;healer`; [`empathylink`][link], `;empathylink` | Healer: `friends`, `healer_waggle_set`, selected healing/transfer abilities; links: `hunting_buddies`, `has_hodierna`, `noheal_empathylink` as applicable | Patient intervention consumes resources and can transfer dangerous injuries. Verify permissions, abilities and that transfer has ended. No public bot or unattended service. |
| Guardian Spirit | Generic `cast`/`buff` and [spell metadata][spell-data]; no dedicated Guardian control loop found in the pinned DR root scripts | Learned spell, verified cyclic/channeling, enough resources, own confirmed summon and explicit behavior | Keep manual by default; generic casting is not lifecycle, targeting or crowd protection. A focused guard is only a potential gap after attended proof. |
| Craft and work orders | [`workorders`][workorders], `;workorders <discipline> [repair\|turnin\|continue]`; core `DRCC` plus discipline scripts | Supported modes include `remedies`, `tailoring`, `blacksmithing`, `weaponsmithing`, `shaping`, `carving`, `artificing`, `tinkering`; `crafting_container`, `crafting_items_in_container`, hometown/override and crafting data; actual tools, materials and logbook | Mode/discipline support is finite. Can buy, consume, move, repair or turn in items. Configure one proven discipline with approval and adequate storage; no competing crafting engine. |
| Locksmithing | [`locksmithing`][locksmith], `;locksmithing [once]`; [`pick`][pick], `;pick [source=<container>]` (also `debug`, `refill`, `all`, `quick`/`normal`/`careful`, `stand`) | Trainers via `training_box_list`, `consumable_lockboxes`; live boxes via `picking_box_source` or `pick.picking_box_sources`, with verified ring/container/disposition | Live traps/disposal; `all` bypasses mindlock stop and assumption arguments skip identification. Do not combine with another hands/box owner. Defer until supplies and destinations known. |
| Inventory, gear management | [`inventory-manager`][inventory], `;inventory-manager count [description]`, `save`, `search <item>`, `list [name]`; [`registergear`][registergear], `;registergear` | Inventory modes use their own storage prerequisites; registration needs `gear_sets` and registrar, selected `set_name` defaults to `standard`; runtime swaps are `EquipmentManager` with verified gear | Count misses closed containers; save writes a local inventory database and can query special storage. Registration travels and changes item registration. No new inventory manager; passive completeness and gear preflight remain gaps. |
| Banking, loot, skinning | `DRCM.deposit_coins` / `withdraw_exact_amount?`; [`sell-loot`][sell], `;sell-loot [town]`; `combat-trainer` loot/skinning processes; [`bankbot`][bankbot], `;bankbot start [announce] [greet]` | Town data, currency and containers; combat `loot_bodies` and `skinning` map, tools/bundle; sale `sell_loot_*`; bankbot ledger/character interactions | Collection is not sale. Sale can move, exchange/deposit and lose control of sold items; bankbot is a service, not routine personal bank management. No enables, sales, transfers or material spending by default. |
| Advancement and skill monitoring | [`circlecheck`][circlecheck], `;circlecheck [brief\|short\|next] [target-circle]`; [`tdps`][tdps], `;tdps`; `;display exp-status`, `DRSkill`; [Genie Analytics][genie-stable-settings] for local history | Fresh parsed ranks and guild/circle; compare to the game's `EXP CIRCLE` and `INFO`; actual local Analytics data not confirmed | `tdps` is a model, not authoritative spendable balance; missing skills can be mistaken for zero. Check built-in history before adding a project history tool. |
| Profile and baseline | [`validate`][validate], `;validate [verbose] [suffix]`; passive APIs above | Active runtime and correct profile path; known inputs before any nonempty live profile | Upstream covers linting and session state. The repository's only planned initial runtime addition is no-commands status; an auditable snapshot/history is a possible later gap. |

See [Combat Empath](combat-empath.md) for the action policy, [Training plan](training-plan.md) for sequencing, and [Roadmap](roadmap.md) for acceptance gates.

[entry]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lich.rbw
[loader]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/common/gameloader.rb
[version]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/version.rb
[gems]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/Gemfile
[init]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/init.rb
[constants]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/constants.rb
[script]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/common/script.rb
[builtins]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/common/client_commands/builtins.rb
[globals]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/global_defs.rb
[log]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/common/log.rb
[updater]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/update.rb
[sync]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/common/update/script_sync.rb
[startup]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/drinfomon/startup.rb
[stats]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/drinfomon/drstats.rb
[skill]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/drinfomon/drskill.rb
[xp]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/drinfomon/drexpmonitor.rb
[spells]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/drinfomon/drspells.rb
[room]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/drinfomon/drroom.rb
[objects]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/common/gameobj.rb
[map]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/common/map/map_dr.rb
[commons]: https://github.com/elanthia-online/lich-5/tree/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons
[common]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons/common.rb
[arcana]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons/common-arcana.rb
[craft]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons/common-crafting.rb
[healing]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons/common-healing.rb
[items]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons/common-items.rb
[money]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons/common-money.rb
[travel]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons/common-travel.rb
[equipment]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons/equipmanager.rb
[setup]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/common/setup_files.rb
[transform]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/common/settings_transformer.rb
[dr-settings]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/dependency/settings_config.rb
[genie]: https://github.com/GenieClient/Genie5/blob/d1373a51750437c74d3da9b1250125a33c2dc564/README.md#lich-5-interoperability
[genie-settings]: https://github.com/GenieClient/Genie5/blob/d1373a51750437c74d3da9b1250125a33c2dc564/docs/SETTINGS_REFERENCE.md#lich
[genie-stable-settings]: https://github.com/GenieClient/Genie5/blob/45c68635fe07d9160d72ada27c8a30e3c063e8e3/docs/SETTINGS_REFERENCE.md
[genie-adapter]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/common/frontend/genie.rb
[dependency]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/dependency.lic
[install-retired]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/dr-scripts_install.lic
[base]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/profiles/base.yaml
[base-empty]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/profiles/base-empty.yaml
[empath-sample]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/profiles/Samples/SampleEmpath-setup.yaml
[rizzoli]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/profiles/Samples/Empath/Rizzoli-setup.yaml
[rizzoli-back]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/profiles/Samples/Empath/Rizzoli-back.yaml
[validate]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/validate.lic
[go2]: https://github.com/elanthia-online/scripts/blob/d862c121b90badfc2ea9bd0a63a1c9cb4d8b60d6/scripts/go2.lic
[hb]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/hunting-buddy.lic
[ct]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/combat-trainer.lic
[crossing]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/crossing-training.lic
[t2]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/t2.lic
[manager]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/training-manager.lic
[magic]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/magic-training.lic
[cast]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/cast.lic
[buff]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/buff.lic
[healme]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/healme.lic
[healer]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/healer.lic
[link]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/empathylink.lic
[spell-data]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/data/base-spells.yaml
[workorders]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/workorders.lic
[locksmith]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/locksmithing.lic
[pick]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/pick.lic
[inventory]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/inventory-manager.lic
[registergear]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/registergear.lic
[sell]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/sell-loot.lic
[bankbot]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/bankbot.lic
[circlecheck]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/circlecheck.lic
[tdps]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/tdps.lic
