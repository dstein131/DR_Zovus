# Combat Empath: safety model

**Design only.** Zovos is an Elf Empath at circle 140. As of 2026-12-01 one
attended construct hunt (standard gigantic lachmates via `,t2 t2`) has been
run; spellbook, abilities, shock history and safe routes beyond that zone
remain unverified. Circle is not proof of any of them. `;zovos-status` sends
no game commands. Do not start a combat, travel, healing, or pet script as
part of setup.

The project requires attended play: remain able to respond in the game and stop scripts before stepping away. See the [archived in-game POLICY 16 text](https://elanthipedia.play.net/index.php?title=Policy:Scripting_policy&oldid=454663) and check the current game policy before trials.

## What is safe to attempt?

| Target or action | Verified mechanic | Project rule for any later trial |
| --- | --- | --- |
| Living creature or player | Direct injury from weapons or damaging magic can cause [Empathic Shock][shock]. A miss does not establish safety. | Never authorize direct damage. No PvP targeting or player-dependent area effects. Start with defensive/manual play, not a bypass of the game's attack safeguard. |
| Construct | [Constructs][construct] lack independent life essence and can be attacked directly. Some apparently animated creatures are living; the [Awaken Forest][construct] spawn is a documented counterexample. | Confirm full creature identity and class with the game's documented [`PERCEIVE <creature>`][perceive] before any offense. The game reports whether life essence is present, absent, or twisted; implicit assumptions from names, nouns, visuals, or a stale room list are not evidence. |
| Undead | [Absolution][absolution] permits direct offense against undead while its effect remains; it does not make living targets safe. It is a scroll-only ritual, reduces effective Empathy and Stamina, and conflicts with casting it while Gift of Life is active. The game's warning precedes expiry. | Do not assume knowledge, focus, cast success, minimum remaining duration, or current effect. Stop offense before expiry or on warning, stale state, unknown protection, or changed target. Shock immunity is distinct from whether a given attack works against that undead. |
| Mixed room, unidentified/new target, changed room or encounter | The script mode is not proof of the room's population; multiple creatures can share a noun. | Disable direct offense on ambiguity. A previously observed room ID or species does not authorize later spawns. No mixed-zone trial until an independently verified target gate exists. |
| Debilitation and Targeted Magic | [Lethargy][lethargy] is a contested Debilitation spell with its own effects. [Paralysis][paralysis] is a specific **non-damaging** TM spell and its mechanics note explicitly says it does not cause shock. Not all TM or debilitation is equivalent. | Allowlist by exact known spell, validated non-damaging behavior or permitted target class, and verified target—not by skill category. Test prepare, target, cast, and result separately; a `harmless` YAML label is not a game guarantee. |
| Defenses and armor | The [Empath guild reference][empath] distinguishes defensive hunting from direct injury. Shield, armor and avoidance do not need an offensive rotation to be evaluated; some training maneuvers may mix defense with offense. | Isolate the defense trial and review each configured action. Backtraining weapons requires a separate target and gear review; lower weapon ranks do not make high-level defenses sufficient protection on their own. |
| Manipulate | [Manipulate Friendship][manipulate] is learned, uses concentration, is penalized by shock, and cannot be relied on against constructs or undead. Friendly creatures can still use special attacks or act against others. | Confirm learned ability and compatible opponent; never assume success or use it as an emergency guarantee. Stop on shock, bad responses, or resource loss. |

Pinned [`combat-trainer.lic`][ct] `is_offense_allowed?` returns true for non-Empaths/`permashocked`, `construct` mode, or `undead` mode with cached `DRSpells.active_spells['Absolution']`. It does **not** classify each target in that predicate. Its `harmless` spell handling can bypass the offense restriction, and its shock watcher reacts after messaging. The [pinned sample][sample] explicitly warns that construct mode has no failsafe. Do not set `permashocked` to suppress safety or copy the example to Zovos. `d#`, `r#`, and `innocence` represent trainer modes, not a guarantee of harmless play or successful disengagement; review gear changes, combat abilities, spell hooks, and cleanup steps as well as weapon attacks.

## Guardian Spirit is a separate workflow

[Guardian Spirit][guardian] is an advanced cyclic Utility spell with prerequisites, not an innate capability. Holding it consumes upkeep; complete insensitivity prevents a new cast, while partial shock can make casting harder. The guardian's effectiveness and TM experience depend on the Empath's TM, upkeep mana, and a creature that actually teaches TM. It is summoned passive by default; higher aggression can engage other entities in the room. Ordinary undead attacks can require a suitable blessed weapon. A guardian can despawn or drop a supplied weapon; do not hand it valuable gear or assume its disappearance is harmless.

Verify known spell/feats, cyclic and channeling behavior, resource headroom, visible ownership and the summon response in a separately approved manual trial. Keep passive behavior as the initial baseline; distinguish behavior from combat stance. Do not auto-recast on ambiguous loss or send orders to an unidentified guardian. Check approved single-target selection, stop result and pet disposition before considering any controlled use. Generic `cast` / `buff` does not provide Guardian-specific lifecycle and cancellation guarantees.

**Operator decision, 2026-12-01.** After a manual trial showed much better Targeted Magic learning, the operator chose script-managed Guardian Spirit for every hunt, not as a one-zone exception. `Zovos-setup.yaml` lists it under `buff_spells`, so any `combat-trainer` run summons it, recasts it whenever it leaves the active-spell list, and sends `COMMAND WARRIOR TO BEHAVIOR AGGRESSIVE` after each cast. This replaces the auto-recast and passive-baseline rules above for Guardian Spirit; an aggressive warrior attacks every creature in the room, including other players' warriors, so check who else is present in a new area. The script still gives no targeting, stop or dismissal control: `RELEASE CYCLIC` remains manual. Only the lachmate estate has been tried; each new zone needs its own attended first run.

### Guardian Spirit review, 2026-12-02

Read from the installed `combat-trainer.lic`, `hunting-buddy.lic`, `t2.lic` and Lich's `common-arcana.rb`, and from the [Guardian Spirit][guardian] page. Nothing here was run in game.

| Question | Finding | Response (installed 2026-12-02 unless noted) |
| --- | --- | --- |
| Is the order's reply verified? | No. In `after:` the order is sent right after the cast even if the cast failed, and the `matches` only end the wait; the result is ignored. | Use the spell's `command:` key instead. combat-trainer then waits up to ten seconds for a warrior in the room before sending it. The reply is still not checked: its text has to be captured in game first. |
| Can it be summoned twice? | No. A cyclic buff is recast only when it is absent from the active-spell list (`check_buffs`). | None needed. |
| Is a lost warrior noticed? | No. If the warrior is gone while the spell stays up, nothing recasts. What the game does to the spell when a warrior dies is not known. | `zovos-guardian` runs beside the hunt and warns when the spell is active with no warrior in the room for 30 seconds, and when the spell drops three times in ten minutes. |
| What happens on interruption or shutdown? | hunting-buddy stops combat-trainer and its `during` scripts when it exits or is killed. T2, hunting-buddy and combat-trainer each release cyclic spells on exit (`DRCA.release_cyclics`), unless a spell is listed in `cyclic_no_release`, which is not set. combat-trainer also releases cyclics when it finishes a hunt normally. | Keep `cyclic_no_release` unset. After any kill, confirm in the active-spell list that Guardian Spirit is gone; `RELEASE CYCLIC` by hand if not. |
| Can it attack other players' creatures? | Yes, when aggressive: any creature in the room, including other warriors, and that may give the other player consent. hunting-buddy only settles in a room with no player outside the group, but nothing reacts if one arrives later. | `Zovos-t2.yaml` now sets the aggressive order itself, so the reviewed lachmate hunt no longer depends on the shared file. Removing the order from the shared `Zovos-setup.yaml`, so that any other profile gets a passive warrior, is staged in `profiles/proposed/` and not yet deployed. `zovos-guardian` warns when another player is in the room with a warrior; it sends nothing. `COMMAND WARRIOR TO BEHAVIOR DEFENSIVE` or `PASSIVE` is the setting the reference advises for shared rooms. |

`zovos-guardian` reports and never acts, on purpose: an automatic change of the warrior's behavior would be a guess at a reply that has not been seen. Healing is untouched: the `healing`, `healme` and `vh` spell sets are the same in the working and proposed files, and a test fails if they change.

## Stopping T2 and what it leaves behind

Read from the installed scripts on 2026-12-02; the live steps are in the [checklist](live-validation.md).

| Event | What stops | What is left to the operator |
| --- | --- | --- |
| `$T2.shutdown` (controlled) | T2 finishes the current block, runs `t2_after_shutdown` (empty) and exits. After a hunt, hunting-buddy has already walked to the safe room. | Nothing, normally. |
| `;kill t2` in a town block | T2 stops the scripts it started; that is `zovos-train`, which stops the trainer and any `go2` it started. Cyclic spells are released. | A started action may still finish (a climb, a prepared spell: `magic-training` releases its own). |
| `;kill t2` in a hunt | T2 → `zovos-train` → hunting-buddy → combat-trainer and the `during` scripts. Cyclic spells are released. | **The character is still in the hunting room, possibly engaged, weapon in hand.** `RETREAT`, stow and leave by hand. `$HUNTING_BUDDY.stop_hunting` ends the hunt cleanly instead. |
| A block ends with the character bleeding, stunned, dead or under `health_threshold` | `zovos-train` asks T2 to shut down; no further block starts. hunting-buddy itself leaves a hunt on bleeding and exits the game below `health_threshold`. | Heal, then restart. Nothing moves the character. |
| A script T2 starts fails | T2 reports it and rescans. `zovos-train` counts it; three in a row and the block is skipped for 30 minutes. | Read the message. |
| Disconnect | Lich's scripts end with the connection. Nothing restarts. | After reconnecting, check `HEALTH`, the room and the hands before starting again. |

A broad cleanup command is deliberately absent. Each script stops only what it started, so a script the operator started by hand is never touched; `zovos-train` will not even start beside a running copy of its script or a running `go2`.

## Shock, healing, and stop conditions

- **Shock:** Stop any potentially damaging actions as soon as shock is signaled or its state cannot be trusted. Shock can initially stun and progressively diminish Empathy and self-healing; complete insensitivity disables many abilities, including taking wounds from others and newly summoning Guardian Spirit. Some basic healing spells still function at reduced power. The [game reference][shock] and [archived developer explanation][shock-post] distinguish temporary recovery while online, voluntary sharing with another Empath, and a recovery quest for complete insensitivity. None is automatic project recovery. A healed-looking character is not evidence that shock is zero.
- **Self-healing:** Verify actual wound/bleeding status, observed vitality and the ability to cast the chosen healing spell. [`healme` is active spell use](upstream-reference.md#capability-matrix); do not use it as a status probe or let it race the buff or combat caster. Self-healing does not justify remaining engaged while conditions deteriorate.
- **External healing:** [Healing][empath-healing] commonly links and transfers wounds, scars or other conditions to the Empath, not merely a generic spell on a patient. A partial transfer can become a full or uncontrolled transfer. Use only a verified ability, known condition and specific approved patient; do not take injuries you cannot clear. Verify the link/transfer has ended; the game documents `BREAK <patient>`/`BREAK ALL` for ordinary links. Persistent/Unity handling must be verified separately. Do not accept unknown patients or automate shock transfer.
- **Preflight and stop:** An approved trial must have known fresh vitality, wound/bleeder status, fatigue, balance, mana, concentration, condition and engagement, and available approved equipment. Set thresholds only after baseline and observed resource use; low values, severe wounds, active blood loss, stun, immobilization, unconsciousness, death, unexpected combat, lost gear, failed preparation/cast/navigation, unexpected transition, disconnection, or unrecognized responses mean stop and report. Never substitute uninitialized or stale values for healthy state. No speculative standing, healing, re-equip, recast, reconnect, or move loop.
- **Disengagement:** Cancel project action and owned child scripts, then confirm who still owns casting, movement, healing transfers and Guardian control. Hand control back to the operator. [RETREAT][retreat] cancels an advance or attempts to move back one engagement range; it requires standing and can be blocked. It does not confirm the room is safe or that navigation is possible. Any later approved automated fallback needs bounded attempts, verified disengagement and verified destination, with immediate reporting when blocked. `gosafe` moves and manipulates hands; it is not a universal emergency override.

Before any live combat can be proposed, verify the character baseline and actual installed upstream sources, select one allowed activity and route, inspect resolved YAML and all hooks, validate the profile, and rehearse abort paths offline. Explicitly approve any attended trial independently of the docs or syntax checks. See [training](training-plan.md) and [roadmap acceptance gates](roadmap.md).

[empath]: https://elanthipedia.play.net/Empath
[shock]: https://elanthipedia.play.net/index.php?title=Empathic_shock&oldid=690228
[shock-post]: https://elanthipedia.play.net/Post:Shock_Rewrite_-_07/21/2012_-_21:22
[construct]: https://elanthipedia.play.net/Construct
[perceive]: https://elanthipedia.play.net/Perceive_command#Empath_Options
[absolution]: https://elanthipedia.play.net/index.php?title=Absolution&oldid=691656
[paralysis]: https://elanthipedia.play.net/index.php?title=Paralysis&oldid=664573
[lethargy]: https://elanthipedia.play.net/index.php?title=Lethargy&oldid=621940
[guardian]: https://elanthipedia.play.net/Guardian_Spirit
[manipulate]: https://elanthipedia.play.net/Manipulate_ability
[empath-healing]: https://elanthipedia.play.net/Empath_healing
[retreat]: https://elanthipedia.play.net/Retreat_command
[ct]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/combat-trainer.lic
[sample]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/profiles/Samples/SampleEmpath-setup.yaml
