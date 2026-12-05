# Combat Empath: safety model

**Design only.** Zovos is an Elf Empath at circle 140. As of 2026-12-01 one
attended construct hunt (standard gigantic lachmates via `,t2 t2`) has been
run. The [recorded spellbook](training-plan.md#december-4-operating-plan-what-the-43-blocks-actually-showed)
confirms training candidates, not the ability to cast them safely today.
Shock history and safe routes beyond that zone remain unverified. `;zovos-status` sends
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

## Ashu defense trial (experimental, not part of T2)

**Keep the standard lachmate hunt for weapon backtraining.** Its published
range ends at 550. Recorded Parry 559 and Shield 613 are better candidates
for an Ashu trial than Evasion 670: the Ashu page reports an Evasion soft
cap near 660. These are different observations, not a guaranteed learning
rate. See the [baseline and weapon comparison](training-plan.md#defenses).

### Which grounds overlap 550–800?

Entries below are **reported construct species**, not a target allowlist.
Ranges are published general teaching ranges, not safe entrance ranks or
per-defense caps. Spawn *rates per minute* have not been established for
any of them. A crowd size or a spell trigger is not a spawn rate.

| Creature / published ranks | Attacks and crowd risk | Access from Crossing / trial decision |
| --- | --- | --- |
| [Ashu hhinvi, 500–700](https://elanthipedia.play.net/index.php?title=Ashu_hhinvi&oldid=591414) | Melee, blunt-shaped arms; reforms to heal and can reveal hiding. No listed spells. Up to **four** reported; one only for this trial. | [Muspar'i transport](https://elanthipedia.play.net/Travel_map): public airship from Crossing or Hvaral sand barge (passport to pass Fornsted on the overland approach). Then [Velakan Trade Road, map 46](https://elanthipedia.play.net/RanikMap46), dunes of Migen'hhs Pat'shhry. Other species on the map; exact paths, fares, account access and safe exit untested. |
| [Salt golem, 500–700](https://elanthipedia.play.net/index.php?title=Salt_golem&oldid=553482) | Melee; neither spells nor special attacks listed. Swarm limit unknown. | [Basalt Isle, map 90f](https://elanthipedia.play.net/RanikMap90f), Qi archipelago; several other species on the island. No verified Empath approach, return transport or installed `salt_golem` zone; defer. |
| [Crauyarin scuttler, 515–725](https://elanthipedia.play.net/index.php?title=Crauyarin_scuttler&oldid=693701) | Melee/ranged; Trabe Chalice and Crystal Dart. At **three** in the room Enrichment can make a dart lethal; maximum swarm unknown. | [Southern Trade Route, map 62](https://elanthipedia.play.net/RanikMap62), same regional map as the lachmate hunt; non-Premium listed. Exact incursion and return untested. The existing `def` profile is **not** the Ashu observer and has no per-target gate. |
| [Fibrous clay slayer, 515–725](https://elanthipedia.play.net/index.php?title=Fibrous_clay_slayer&oldid=690489); [standard clay slayer, 625–925](https://elanthipedia.play.net/index.php?title=Clay_slayer_%28creature%29&oldid=690484); [glazed, 750–1,200](https://elanthipedia.play.net/index.php?title=Glazed_clay_slayer&oldid=690494) | Weapons, Anther's Call, area fragments that can lodge and worsen wounds, beam, multi-hit spin. Attack range and numerical swarm caps unknown. | [Siksraja region west of Langenfirth](https://elanthipedia.play.net/Siksraja), [Noladet Ala, map 147](https://elanthipedia.play.net/RanikMap147). Installed zones `clay_slayer_fibrous`, `clay_slayer`, `clay_slayer_glazed`. Same noun across tiers: do not use it to pick a room or target. Standard overlaps 700–800; glazed starts near the upper end and is not a first trial. No verified safe ingress/egress. |
| [Andesite gargoyle, 550–850](https://elanthipedia.play.net/index.php?title=Andesite_gargoyle&oldid=668044) | Melee, no spells or special attacks listed; swarm unknown. | Taisidon quest/event only. Neither current access nor a repeatable route established; not a regular training ground. |

**Source check, not route validation:** installed Lich 5.25.1 and DR-Scripts
checked 2026-12-04; compare [pinned hunting data][hunt-zones], [combat-trainer][ct],
and [Lich pin / installed version differences](upstream-reference.md).
`ashu_hhinvi` contains six map rooms but the source itself says it needs a
remap. All six have UIDs in the inspected local map. That does **not**
verify present occupants, transport, account eligibility, or a safe room.

### Running one supervised defense sample

1. **In safety, before travel:** obtain separate approval. Review the
   [Ashu overlay](../profiles/Zovos-ashu.yaml) and confirm the return route
   and backup plan on foot at the site before exposure. Verify the existing
   standard armor set, leather shield, and a familiar parry-capable weapon
   are actually ready; no equipment change is part of this trial. Confirm
   `HEALTH`, no bleeding/wounds, fresh zero shock ([diagnostic example](empath-workflows.md)),
   full vitality, adequate stamina, mana, concentration, and `None` burden.
   Do not bypass the existing backpack/pouch [maintenance handoff](loot-maintenance.md).
   Stop competing automation; no Guardian, damaging reactive effect, or
   auto-attack for this non-offensive scout. Do not disable defensive hunt
   settings to achieve this: if the setup cannot be isolated, do not enter.
2. **At the boundary:** scout by hand, without a hunt script. Check `LOOK`
   and [ASSESS](https://elanthipedia.play.net/Assess_command): no other PC,
   pet, second creature or ambiguous encounter. Confirm the *one exact*
   ashu hhinvi by fresh `PERCEIVE <creature>`; require the named response
   that it **lacks any life essence** ([documented responses][perceive]).
   A living essence, twisted essence, no reply, or loss of the individual
   means **stop**, not a second guess. Recheck `ASSESS` immediately before
   the observation. If approach or disengagement is uncertain, leave.
3. **After a separately approved install**, `;zovos-ashu` prints the
   checklist; `;zovos-ashu observe` watches one creature for at most 60
   seconds. Keep the same Parry-first defensive setup. Do **not** run
   `hunting-buddy ashu`, `combat-trainer construct`, or `t2 ashu`. The
   [observer](../scripts/custom/zovos-ashu.lic) reads `t2` then `ashu`;
   the empty hunt and training lists enqueue nothing. It does not start any
   script, change gear or stance, cast, target, attack, travel, loot, or
   heal. Healing sets, retreat settings, and Guardian's defensive order
   remain available to their existing workflows, not claimed by this one.
4. **Stop on the first problem.** The observer checks a recent stream
   prompt, unique mapped UID/title, NPC nouns **and** the [individual
   creature roster][lich-creatures], a recent initial `ASSESS`, and cached
   condition. It ends on a changed creature/room frame, another PC/creature
   or script (apart from `dependency`), wound/bleeding/stun, lost vitality,
   a lower mana/stamina/concentration reading, or a failed check. A prompt
   is not a refresh of every cache. It cannot
   see an unreported injury, guarantee the exit, certify gear, resources or
   shock, or prevent an attack between polls. Stop on any warning, shock,
   gear loss, deteriorating resources/balance, unexpected engagement,
   disconnect, or unclear message **without waiting for it**.
   `;kill zovos-ashu` stops only the observer. Disengage manually, verify the
   retreat and arrival, then recheck `HEALTH` and shock. No automatic retry.
5. **Record the result, not just elapsed time.** Note actual exposure
   minutes, starting/ending Parry, Shield and Evasion mindstates and rank
   percentages, stance/gear, minimum vitality, peak simultaneous creatures,
   injuries, exit and stop reason. Compare change per exposed minute to
   matched lachmate sessions, separating interrupted, capped and no-contact
   windows. Do not extend a risky sample to get a positive number. Repeated
   useful Parry/Shield gains **and** uneventful exits with no injury/shock or
   resource failures are prerequisites for even proposing a change. Evasion
   may need a different ground. The default does not change automatically.

**Offense is a separate decision, never an observer result.** Even a
successful sample authorizes no attacks. A later separately approved,
attended single-target manual test would require fresh `PERCEIVE` **before
each action** on the same unambiguously selected individual; never attack
an implicit/next target. On any intervening change, ambiguous selector or
unrecognized reply, do nothing. No repeats, sweeps, AoE, offensive pet
orders, damaging triggered effects or `construct` mode. Never bypass the
game's shock safeguard. Offline mocks verify refusal/observation only; no
Ashu combat, survival, travel, or experience rate has been verified live.

## Guardian Spirit is a separate workflow

The October 2026 announcement confirms Guardian Spirits can now be healed.
See the [combat training review](empath-workflows.md#combat-training-review)
for the upstream gap and manual prerequisites. Auto-healing the warrior is
not enabled.

[Guardian Spirit][guardian] is an advanced cyclic Utility spell with prerequisites, not an innate capability. Holding it consumes upkeep; complete insensitivity prevents a new cast, while partial shock can make casting harder. The guardian's effectiveness and TM experience depend on the Empath's TM, upkeep mana, and a creature that actually teaches TM. It is summoned passive by default; higher aggression can engage other entities in the room. Ordinary undead attacks can require a suitable blessed weapon. A guardian can despawn or drop a supplied weapon; do not hand it valuable gear or assume its disappearance is harmless.

Verify known spell/feats, cyclic and channeling behavior, resource headroom, visible ownership and the summon response in a separately approved manual trial. Keep passive behavior as the initial baseline; distinguish behavior from combat stance. Do not auto-recast on ambiguous loss or send orders to an unidentified guardian. Check approved single-target selection, stop result and pet disposition before considering any controlled use. Generic `cast` / `buff` does not provide Guardian-specific lifecycle and cancellation guarantees.

**Operator decision, 2026-12-02.** Keep script-managed Guardian Spirit for every hunt, not as a one-zone exception, and switch the warrior from passive to defensive after summoning. The shared and T2 profiles both set `command: warrior to behavior defensive` under `buff_spells`. [`combat-trainer.lic`][ct] handles the order after each cast, including recasts when the spell is no longer active. Manual casts and other casting scripts do not use that hook; order the warrior manually in those cases. Only the lachmate estate has been tried; confirm the defensive reply and Targeted Magic learning on an attended run.

Both profiles now set `cast: cast custom`. The installed and pinned
combat-trainer pass that string to Lich as the cast command, independently
of the defensive order. Per the [game reference][guardian], `CAST CUSTOM`
selects the registered warrior instead of a random alfar. An altered
Guardian Spirit remains an `alfar warrior`, so keep the existing `warrior`
selector and watcher. Verify the actual appearance and ownership in the
[attended checklist](live-validation.md#1-baseline-safe-room-nothing-running)
before relying on it in combat.

### Guardian Spirit review, 2026-12-02

Read from the installed `combat-trainer.lic`, `hunting-buddy.lic`, `t2.lic` and Lich's `common-arcana.rb`, and from the [Guardian Spirit][guardian] page. Nothing here was run in game.

| Question | Finding | Response |
| --- | --- | --- |
| Is the order's reply verified? | No. The old `after:` hook sent the order immediately and did not verify success. | The profiles use `command:` instead. combat-trainer polls for a warrior for roughly ten seconds, then sends the order even on timeout. It does not confirm ownership or check the reply. If the summon or reply is unclear, stop the hunt rather than assuming success. |
| Can it be summoned twice? | No. A cyclic buff is recast only when it is absent from the active-spell list (`check_buffs`). | None needed. |
| Is a lost warrior noticed? | No. If the warrior is gone while the spell stays up, nothing recasts. What the game does to the spell when a warrior dies is not known. | `zovos-guardian` runs beside the hunt and warns when the spell is active with no warrior in the room for 30 seconds, and when the spell drops three times in ten minutes. |
| What happens on interruption or shutdown? | hunting-buddy stops combat-trainer and its `during` scripts when it exits or is killed. T2, hunting-buddy and combat-trainer each release cyclic spells on exit (`DRCA.release_cyclics`), unless a spell is listed in `cyclic_no_release`, which is not set. combat-trainer also releases cyclics when it finishes a hunt normally. | Keep `cyclic_no_release` unset. After any kill, confirm in the active-spell list that Guardian Spirit is gone; `RELEASE CYCLIC` by hand if not. |
| Can it attack other players' creatures? | An aggressive warrior can attack any creature in the room, including other warriors, which may give the other player consent. | Both profiles now request defensive behavior. `zovos-guardian` still warns when another player is in the room with a warrior; it sends nothing. Do not treat the requested behavior as confirmation that the game applied it. |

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

The T2 loot guard requests the same orderly stop for a full pouch or a
confirmed encumbrance stop. Before the hunt and after a safe return, it also
checks the box backlog in the fae-woven silk backpack only. Use the
[attended maintenance guide](loot-maintenance.md) for the handoff; no sales,
bank trips, or restart run from combat.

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
[hunt-zones]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/data/base-hunting.yaml
[lich-creatures]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/creature.rb
