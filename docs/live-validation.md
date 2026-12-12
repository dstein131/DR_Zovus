# Live-validation checklist

The December 3 changes have not been exercised in game. Game observations
from the previous profile are not proof for this rotation. Stop at the
first unexpected result and note it; do not work around it.

Rules for every step: attended, one script at a time, safe room unless the
step says otherwise, with a manual `HEALTH` and shock check first. Commands starting with `,`
are Lich commands typed in Genie; capitals are game commands. Game replies
are described, not quoted, unless they were read in a script; where the
exact text is unknown the step says to record it.

## 0. Prepare (no game connection)

| # | Do | Expect |
| --- | --- | --- |
| 0.1 | `.\tools\validate.ps1` | Every check passes. |
| 0.2 | `ruby tools\training_audit.rb schedule --profile profiles\Zovos-t2.yaml --hours 12 --worst-case` | Every nonfallback block runs in the model; this does not verify game gains or travel. |
| 0.3 | `ruby tools\deploy.rb status` after [deployment](installation.md#deploy-back-up-and-restore) | All managed runtime files match the repository. Never install the T2 profile without its scripts and signature overlay. |

Before testing Guardian Spirit, confirm both the shared and T2 profiles use
`cast: cast custom` and `command: warrior to behavior defensive`. The T2
`buff_spells` map replaces the shared map. Apply both with the
[deployment tool](installation.md).

## 1. Baseline (safe room, nothing running)

| # | Do | Expect | Record |
| --- | --- | --- | --- |
| 1.1 | `,validate t2` | No error. A note about an unknown key would be new information. | Any warning text |
| 1.2 | `HEALTH`, then the shock check you normally use | No wounds, no bleeding, no shock | — |
| 1.3 | `EXP ALL` | 52 skills and the Time Development Points line | Paste into a file; `training_audit.rb import` |
| 1.4 | `EXP CIRCLE` | Empathy is the only unmet requirement | The Empathy rank it asks for (the policy assumes 847) |
| 1.5 | `INFO` | — | Agility, Reflex, Strength into `stats:` in the policy file |
| 1.6 | `APPRAISE` each of: leather helm, plate mask, darkstone hauberk, brigandine gloves, leather shield | The armor type and the areas each covers | `armor_skill` and `covers` in the policy file |
| 1.7 | `,zovos-titles scan empath`, then `,zovos-titles find` for Lifeblade, Fang, Exsanguinator, Hoof, Warrior Empath | Each is either on offer or not | Which are on offer; the last favor's god |
| 1.8 | In a clear room with no Guardian Spirit already active, `PREPARE GS <verified mana>`, then `CAST CUSTOM`. Confirm ownership and appearance with `DESCRIBE WARRIOR`, then `RELEASE CYCLIC` and verify it left. | Your custom alfar appears, stays passive, and leaves on release. Stop if the warrior or its ownership is unclear. | The exact appearance and cast result |

## 2. `zovos-train` on its own

| # | Do | Expect |
| --- | --- | --- |
| 2.1 | `,zovos-train report` | Recent blocks, or "No blocks recorded yet." |
| 2.2 | `,zovos-train t2 max=20 attunement health rooms=10` | The scheduled Empathy walk reports learning. Check both Empathy and incidental Attunement; the redundant scheduled power walk is retired. The private JSONL goes in `DATA_DIR`. |
| 2.3 | `,zovos-train report` | The block from 2.2. |
| 2.4 | `,zovos-train t2 max=1 outdoorsmanship 10 skip_magic room=851` | Stops by the one-minute limit if still running, or sooner on completion or a depleted site. Verify `,list`; no move to another site on depletion. |
| 2.5 | `,zovos-train t2 max=20 fair athletics skip_magic`, wait for the climb to begin, then `,kill zovos-train` | Lich reports `athletics` stopped; the wrapper logs `interrupted`. Verify `,list` and that climbing stopped (the upstream script sends `STOP CLIMB` in cleanup). |
| 2.6 | `,zovos-train t2 hunting-buddy t2` is **not** run by hand here | — |

Not tried on purpose: the refusal to start while bleeding or stunned.
It is covered offline; do not injure the character to see it.

## 3. Each town block once, by hand

Run one trainer at a time, watching. A manual wrapper invocation that
matches a scheduled line can carry the block's existing backoff and fairness
state. The lines below omit `fair` so old T2 timers don't defer these trials.

| # | Line (after `,`) | Expect | Record |
| --- | --- | --- | --- |
| 3.1 | `zovos-train t2 max=20 attunement health rooms=10` | Uses the shared ten-stop route. The first full pass on the changed route should skip the Bard D'Or shop and finish at Pine Needle Path (851). Early stops and resumed routes can end elsewhere. | Empathy delta, minutes, and final room. Before the next hunt, verify `Before hunt:` or the precise preflight stop reason. |
| 3.2 | `zovos-train t2 max=20 athletics skip_magic` | Walks to the climbing practice spot and practices | Whether Athletics moves. If it does not, the block ends on the 20-minute limit: that is the case the limit exists for |
| 3.3 | `zovos-train t2 max=15 outdoorsmanship 10 skip_magic room=851` | Up to ten COLLECT attempts in room 851; a confirmed futile site should end the block early | Minutes, depletion, peak states |
| 3.4 | `zovos-train t2 max=30 study-art scholarship` | One pass of the art gallery; `performance` starts in the background and stops at the end | Whether an instrument was played; minutes taken |
| 3.5 | `zovos-train t2 max=30 appraisal` | The same gallery pass, stopping on Appraisal | Minutes taken |
| 3.6 | `zovos-train t2 max=20 also=Augmentation,Utility magic-training 15 Augmentation,Warding,Utility` | Verify each known spell separately first. The combined trainer goes to room 851 and chooses a skill that needs learning. | Confirm DISCERN, preparation, worn cambrinth charging, cast result, and mana/concentration. Check Arcana and Life Magic in the block report. |
| 3.7 | Verify both daily trainers respond to `training box` and confirm a stocked lockpick ring, then `zovos-train t2 max=15 locksmithing` | Uses only the expected daily training boxes, not real or consumable boxes. Stop on a missing pick, wrong box, or uncertain reply. | Which trainers taught; verify stow and remaining picks. |
| 3.8 | Verify the textbook selector and a readable chart, then `zovos-train t2 max=12 first-aid` | Reads the black leather textbook, then puts it away. | Check First Aid movement and the study result. |

If a block times out, check why and review safe limits before running T2.
Do not raise a limit simply to make a stuck trainer run longer.

## 4. Hunt checks, by hand, watched throughout

The lachmate table below is for **manual weapon backtraining** only.
Scuttlers are now the T2 default; follow the separate scuttler checklist.

Fare for the ferry on hand. Confirm with `PERCEIVE` that the creatures in
the estate have no life essence before any attack, as before.

Use the [loot checklist](#loot-sale-and-bank-check) on both legs. A usable
gem pouch is needed for manual gem collection, not for the T2 loot loop.

| # | Watch for | Expect | Record |
| --- | --- | --- | --- |
| 4.1 | After the equipment and construct checks, `,zovos-train t2 hunting-buddy t2` | Runs the guarded hunt block once: first a signature leg (`construct t2 sig`), then the full rotation (`construct t2`); up to 20 minutes each. A full leg can be skipped. | Which legs started, and travel time. |
| 4.2 | Guardian Spirit | On the initial cast and any natural recast, confirm combat-trainer sends `CAST CUSTOM`, your custom warrior appears, and the trainer sends `COMMAND WARRIOR TO BEHAVIOR DEFENSIVE`. Stop if the summon or reply is unclear. | **The game's exact reply to that command** and whether Targeted Magic learns |
| 4.3 | `zovos-guardian` | One line saying it is watching; nothing else unless a warrior goes missing, the spell drops three times in ten minutes, or another player arrives | Any warning and whether it was right |
| 4.4 | Stance | With a melee weapon in hand, Parry at 100; with Bow, Crossbow, Slings or the offhand weapon, Evasion and Shield first | Stance lines |
| 4.5 | Combat spells | Refresh, Manifest Force and Blood Staunching in turn; Strange Arrow and Lethargy at constructs. combat-trainer may announce that it is suppressing Targeted Magic or Debilitation after three casts with no gain | Which were suppressed |
| 4.6 | Light Thrown | The club is thrown and picked up again | Whether Light Thrown moved |
| 4.7 | If another player enters | `zovos-guardian` warns. Confirm defensive behavior; if uncertain, stop the hunt rather than relying on the warning alone | What you did |
| 4.8 | `,zovos-stop` or normal end | Within the normal upstream hunt cleanup, hunting-buddy stops its children, releases cyclic spells, and returns to the safe room | Verify the actual room, cyclic, hands and script list. |
| 4.9 | `EXP ALL` | — | Import; compare with 1.3 using `training_audit.rb plan --before … --after …` |

### Crauyarin scuttler defense trial

The [Southern Trade Route][scuttler] profile is T2's default hunt, but both
scheduled hunt slots stop before inspection or travel while
`scuttler_trial_verified` is false. T2 does not substitute lachmates when
blocked. Leave the flag off until the attended trial verifies the setup,
target identification before offense, defense gains and reliable retreat.

Installed
and [pinned DR-Scripts][scuttler-zone] list rooms 17001–17006. The wiki lists a 515–725
teaching range and reports that one player's Evasion stayed near dabbling
at 770; neither number establishes Zovos's cap.

1. With T2 stopped, record `EXP EVASION`, `EXP SHIELD USAGE`, and
   `EXP PARRY ABILITY`. Start healthy, with zero shock, no burden, the
   usual armor and shield, ferry fare, and a known exit. Scout the route
   and retreat by hand before running the trial. Confirm the exact
   **Crauyarin** scuttler with `LOOK` and `PERCEIVE <creature>`; require
   the no-life-essence reply before any offense. Do not proceed with
   a mixed roster, uncertain exits, or more than one creature.
2. After scouting, use `,validate def` to check the overlay. The attended
   command is `,hunting-buddy def`, not bare `,hunting-buddy` or
   `,hunting-buddy t2 def`: the
   overlay passes `t2 def` to combat-trainer itself. Hunting-buddy picks
   its own room and can start combat immediately. If you cannot verify
   the exact target before offense, do the initial defense check by hand
   instead. The scripted leg has a five-minute limit, leaves looting and
   skinning off, and requests a stop at Light Burden.
3. Leave immediately if a second creature appears, the roster changes
   unexpectedly, or you see a dangerous dart, injury, shock, or bleeding.
   `,zovos-stop` requests the regular end; use the verified exit by hand
   if delay is unsafe. The monitor polls at two creatures; it cannot
   prevent a lethal Crystal Dart after a third triggers Enrichment.
4. Once back and safe, record the same defense readings, minutes actually
   in combat, highest mindstates, damage taken, and exit result. Compare
   with a lachmate session of similar active combat time. Lachmates remain
   available for manual weapon backtraining.

[scuttler]: https://elanthipedia.play.net/index.php?title=Crauyarin_scuttler&oldid=693701
[scuttler-zone]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/data/base-hunting.yaml

### Loot, sale and bank check

1. Before collecting gems by hand, verify that your selector identifies a single worn,
   **untied** pouch reserved for sales, with room for new gems. Check
   [`STORE LIST`](https://drwiki.play.net/Store_command) and, if needed, set
   `STORE GEMS IN MY <unique worn pouch>` after verifying the selector. Keep gems you
   want to save elsewhere. This workflow does not buy replacement pouches.
2. On both lachmate legs, watch for `LOOT <corpse> TREASURE`. Confirm coins
   are collected but loose gems are **not** automatically stowed. Other
   standard treasure and ammunition may still be stowed; boxes and
   skinning are disabled. Stop on any unexpected gem stow, pouch refusal,
   or dropped item. Looting is disabled for the `def` trial.
3. Back in Crossing, healthy, out of combat, and with T2 stopped, run
   `,zovos-loot`. Follow the [attended maintenance guide](loot-maintenance.md)
   to check the backlog, isolate ordinary gems, and bank excess currency.
   Verify the teller reply, the change in cash and burden, and your ferry
   fare before manually restarting T2.

[`sell-loot`][loot-sale] reads only the shared profile. The T2 banking skip
remains on to avoid pre-hunt `restock`. Do not add a sale to
`hunting_info.after`: [`hunting-buddy`][loot-hunt] also runs that hook on
skipped hunts and when stopping for bleeding.

[loot-sale]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/sell-loot.lic
[loot-hunt]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/hunting-buddy.lic

## 5. Stationary mode (separate trial)

After confirming the spell setup, stop T2 and other trainers, use a known
quiet room, and try `,zovos-stay 1`. It does not navigate. Verify that the
room is unchanged and that it stops without replacing a spell you already
prepared. Try Performance separately after confirming the zills and song
settings. `,kill zovos-stay` cancels the trial. A spell already sent or
roundtime cannot be undone. If a cast or cleanup is unclear, stop and check
the game state manually.

## 6. Under T2

| # | Do | Expect |
| --- | --- | --- |
| 6.1 | `,t2 t2` | The first due hunt selects `def`. While the trial is unverified, the wrapper records `blocked_unsafe` and asks T2 to shut down without starting a hunt. |
| 6.2 | Inspect a few block transitions | Main hunt cooldown 60 minutes from its end; Empathy then due town blocks, with a fallback hunt if none are due. Cooldowns are minimums. Use `,force zovos-train report` if T2 already owns a wrapper instance. |
| 6.3 | `,zovos-stop` | Asks T2 to stop after the current block and an active hunt to wind down. Town trainers finish or time out. Verify the children and location. |
| 6.4 | Emergency only: `,kill t2` | Stops the script chain in place, **not** a walk back. The character may still be engaged. Verify `,list`, combat, cyclics and items immediately; use your known exit. |
| 6.5 | Run `ruby tools\training_audit.rb blocks` or specify a frozen private copy with `--log .local\zovos-train-Zovos.jsonl` | Compare rates, completion, causes and measured activity; old external stops have no confirmed initiator. T2's own "Completed" banner only means the block returned. |

Disconnects: Lich's scripts end with the connection. Nothing restarts by
itself, and nothing should. After reconnecting, check `HEALTH`, where the
character is and what is in hand before starting `,t2 t2` again.

## 7. Roll back

Close Lich and Genie and use `ruby tools\deploy.rb rollback` as in
[installation](installation.md#deploy-back-up-and-restore). Backoff timers
are character state, not runtime files; `,zovos-train reset all` is an
explicit reset from an idle session, not a necessary part of file rollback.

## Still unverified after this checklist

- Whether any creature near Crossing teaches Evasion at 670.
- Whether the perceive-health walk teaches Empathy at 841 ranks fast enough
  to matter for circle 141.
- What the game does to Guardian Spirit when its warrior dies.
- Whether the configured Stealth, First Aid, Locksmithing and Performance
  paths teach reliably with this kit and setup.
