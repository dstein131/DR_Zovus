# Live-validation checklist

Everything in the 2026-12-02 change was tested offline only. This page lists
what still has to be seen in the game, in order, with the command to type
and what to expect. Stop at the first step that does not behave as written
and note what happened; do not work around it.

Rules for every step: attended, one script at a time, safe room unless the
step says otherwise, and a manual `HEALTH` first. Commands starting with `,`
are Lich commands typed in Genie; capitals are game commands. Game replies
are described, not quoted, unless they were read in a script; where the
exact text is unknown the step says to record it.

Status key: **Offline** = covered by tests; **Live** = not yet seen in game.

## 0. Prepare (no game connection)

| # | Do | Expect |
| --- | --- | --- |
| 0.1 | `.\tools\validate.ps1` | Every check passes. |
| 0.2 | `ruby tools\training_audit.rb plan --snapshot character\snapshots\20261201T171241Z.yaml --profile profiles\Zovos-setup.yaml --profile profiles\Zovos-t2.yaml --policy profiles\policy\Zovos-training.yaml` | No `ERROR` line. Two `WARN` lines only: `attunement` and `magic-training` are each started by several blocks. |
| 0.3 | Read the list of changes at the top of `profiles\Zovos-t2.yaml` | Six changes; weapons, gear, zone and spells as before. |
| 0.4 | Done on 2026-12-02 19:31Z with Lich and Genie closed: `Zovos-t2.yaml` to Lich's `scripts\profiles`, `zovos-train.lic` and `zovos-guardian.lic` to `scripts\custom`, each checked by SHA-256. The earlier `Zovos-t2.yaml` is in `.local\backups\manual-t2-20261202T193144401Z-14cffaba` | Three files in place. **Never install the profile without `zovos-train.lic`**: T2 would report a missing script and retry the weapon block without pause. |

Before validating the defensive Guardian Spirit order, confirm the active
profiles use `command: warrior to behavior defensive`. Apply the shared
`Zovos-setup.yaml` with the [deployment tool](installation.md). If the live T2
profile defines its own `buff_spells`, update that profile too; it overrides
the shared map.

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

## 2. `zovos-train` on its own

| # | Do | Expect |
| --- | --- | --- |
| 2.1 | `,zovos-train report` | "No blocks recorded yet." |
| 2.2 | `,zovos-train t2 max=15 attunement rooms=16` | The power walk runs as it does today. When it ends: one line `[zovos-train] Attunement (power walk): completed, …` with Attunement's ranks and learning state before and after. `zovos-train-Zovos.jsonl` appears in Lich's `data` folder. |
| 2.3 | `,zovos-train report` | The block from 2.2. |
| 2.4 | `,zovos-train t2 max=1 outdoorsmanship 10 skip_magic room=851` | After about a minute Lich reports that zovos-train stopped `outdoorsmanship` (and `go2` if it was still walking); the line reads `timed_out`. `,list` shows neither. |
| 2.5 | `,zovos-train t2 max=20 athletics skip_magic`, wait for the climb to begin, then `,kill zovos-train` | Lich reports `athletics` stopped by zovos-train; a `[WARN]` line reads `interrupted`. `,list` shows neither. `STOP CLIMB` if the character is still practicing. |
| 2.6 | `,zovos-train t2 hunting-buddy t2` is **not** run by hand here | — |

Not tried on purpose: the refusal to start while bleeding or stunned.
It is covered offline; do not injure the character to see it.

## 3. Each town block once, by hand

Run the exact line from the profile, one at a time, watching.

| # | Line (after `,`) | Expect | Record |
| --- | --- | --- | --- |
| 3.1 | `zovos-train t2 max=20 attunement health rooms=10` | Walks up to ten rooms, PERCEIVE HEALTH in each, up to five tries ten seconds apart | Whether Empathy moved; minutes taken |
| 3.2 | `zovos-train t2 max=20 athletics skip_magic` | Walks to the climbing practice spot and practices | Whether Athletics moves. If it does not, the block ends on the 20-minute limit: that is the case the limit exists for |
| 3.3 | `zovos-train t2 max=15 outdoorsmanship 10 skip_magic room=851` | Ten COLLECT attempts in room 851 | Minutes taken |
| 3.4 | `zovos-train t2 max=30 study-art scholarship` | One pass of the art gallery; `performance` starts in the background and stops at the end | Whether an instrument was played; minutes taken |
| 3.5 | `zovos-train t2 max=30 appraisal` | The same gallery pass, stopping on Appraisal | Minutes taken |
| 3.6 | `zovos-train t2 max=15 magic-training 10 Augmentation` (then Warding, Utility) | Walks to room 851; DISCERN once per spell; prepares about a fifth of the mana and charges the rest into the worn staff; casts; ends after ten minutes | Whether the staff charges while worn; **Arcana and Life Magic in the summary line** (they are listed when they change); mana and concentration at the end |

If a block takes longer than its `max=`, raise the limit in the profile
before using it under T2.

## 4. One hunt, by hand, watched throughout

Fare for the ferry on hand. Confirm with `PERCEIVE` that the creatures in
the estate have no life essence before any attack, as before.

| # | Watch for | Expect | Record |
| --- | --- | --- | --- |
| 4.1 | `,hunting-buddy t2` start | hunting-buddy searches for a room with no other player, then announces a 30-minute hunt and starts `zovos-guardian` | — |
| 4.2 | Guardian Spirit | On the initial cast and any natural recast, confirm your warrior appears and combat-trainer sends `COMMAND WARRIOR TO BEHAVIOR DEFENSIVE`. Stop if the summon or reply is unclear. | **The game's exact reply to that command** and whether Targeted Magic learns |
| 4.3 | `zovos-guardian` | One line saying it is watching; nothing else unless a warrior goes missing, the spell drops three times in ten minutes, or another player arrives | Any warning and whether it was right |
| 4.4 | Stance | With a melee weapon in hand, Parry at 100; with Bow, Crossbow, Slings or the offhand weapon, Evasion and Shield first | Stance lines |
| 4.5 | Combat spells | Refresh, Manifest Force and Blood Staunching in turn; Strange Arrow and Lethargy at constructs. combat-trainer may announce that it is suppressing Targeted Magic or Debilitation after three casts with no gain | Which were suppressed |
| 4.6 | Light Thrown | The club is thrown and picked up again | Whether Light Thrown moved |
| 4.7 | If another player enters | `zovos-guardian` warns. Confirm defensive behavior; if uncertain, stop the hunt rather than relying on the warning alone | What you did |
| 4.8 | End of hunt | hunting-buddy stops combat-trainer and `zovos-guardian`, releases cyclic spells, walks to the safe room | Guardian Spirit no longer active; hands empty |
| 4.9 | `EXP ALL` | — | Import; compare with 1.3 using `training_audit.rb plan --before … --after …` |

## 5. Under T2

| # | Do | Expect |
| --- | --- | --- |
| 5.1 | `,t2 t2` | T2 announces the first block below its start, then `EXECUTE zovos-train t2 …`. Each block ends with a `zovos-train` summary line. |
| 5.2 | Let it run one full cycle | The hunt first, then town blocks in order for about 25 minutes, each at most once per cooldown, then the hunt again. No block repeats back to back. |
| 5.3 | `,e $T2.shutdown` during a town block | T2 says it will shut down on the next check, finishes the block, and exits. The character stays where the block ended. |
| 5.4 | `,t2 t2` again, then `,kill t2` during a **town** block | Lich reports zovos-train stopped by t2 and the trainer stopped by zovos-train; the block is recorded as `interrupted`; `,list` shows none of them. |
| 5.5 | If you ever `,kill t2` during a hunt | T2 stops zovos-train, which stops hunting-buddy, which stops combat-trainer and `zovos-guardian`; cyclic spells are released. **The character is still in the hunting room and may be engaged**: `RETREAT`, stow, and walk out yourself. Prefer `,e $HUNTING_BUDDY.stop_hunting`, which ends the hunt cleanly and returns to the safe room. |
| 5.6 | After the session: copy `zovos-train-Zovos.jsonl` to `.local\` and run `ruby tools\training_audit.rb blocks --log .local\zovos-train-Zovos.jsonl` | A table of every block: how often it ran, what it taught, and any block with three runs in a row and no progress. |

Disconnects: Lich's scripts end with the connection. Nothing restarts by
itself, and nothing should. After reconnecting, check `HEALTH`, where the
character is and what is in hand before starting `,t2 t2` again.

## 6. Roll back

With Lich and Genie closed, copy
`.local\backups\manual-t2-20261202T193144401Z-14cffaba\Zovos-t2.yaml` back
into Lich's `scripts\profiles`. The two scripts can stay; no profile then
refers to them. `,zovos-train reset all` clears any back-off.

## Still unverified after this checklist

- Whether any creature near Crossing teaches Evasion at 670.
- Whether the perceive-health walk teaches Empathy at 841 ranks fast enough
  to matter for circle 141.
- What the game does to Guardian Spirit when its warrior dies.
- Stealth, First Aid, Locksmithing and Performance: no trainer is confirmed.
