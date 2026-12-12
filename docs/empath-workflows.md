# Attended Empath workflows

These are separate entry points, not scheduled extensions to T2. Stay at the
keyboard, verify `HEALTH` and current shock before training, and stop if you
cannot respond. Do not autostart, resume on reconnect, or run two workflows that
control movement or casting. Commands below use Genie's Lich prefix (`,`).

| Workflow | Start | Stop |
| --- | --- | --- |
| Combat rotation ([T2](../profiles/Zovos-t2.yaml) and [signature leg](../profiles/Zovos-sig.yaml)) | `,t2 t2` after the [hunt preflight](live-validation.md#4-one-hunt-by-hand-watched-throughout) | `,zovos-stop`; emergency `,kill t2`, then verify child scripts stopped and get clear manually |
| [Scuttler defenses](../profiles/Zovos-def.yaml) | T2 defaults to `def` but blocks it pending verification; see the [attended trial](live-validation.md#crauyarin-scuttler-defense-trial) | `,zovos-stop` requests an orderly return; emergency `,kill hunting-buddy` stops in place |
| [Community plant](../profiles/Zovos-plant.yaml) | On site, `,zovos-plant`, then follow the manual procedure below | Preflight exits on its own. Do not send the next action. If you prepared EV but haven't cast, `RELEASE SPELL` only if that prep is yours; `,kill healme` cancels a supervised self-heal if needed |
| Guild patient / plant measurement | In 5713, after the checks below: `,zovos-empathy patient 120` or `,zovos-empathy plant 120`; one manual action only | `,send to zovos-empathy done` after the verified result; `,kill zovos-empathy` cancels **only the observer**, not a link |
| Safe-room self-healing | After training and its children stop: `,zovos-recover check` (diagnosis, no spell). Optional `,zovos-recover once` is disabled by default | `,kill zovos-recover`; check your own prep and condition. No restart, release, travel or second cast is automatic |
| [Stationary guild](../profiles/Zovos-guild.yaml) | In Crossing's Empath courtyard, `,zovos-stay guild`; one native training cast. Play manually only if appropriate for the room | Exits after one cast; `,kill zovos-stay` to cancel. Stop before plant work or when the room needs quiet for patients |
| [Stationary magic only](../profiles/Zovos-magic.yaml) | At the usual magic-training room (851), `,zovos-stay magic`; one native training cast, no Performance | Exits after one cast or when goals are met; `,kill zovos-stay` to cancel |

The original room-agnostic `,zovos-stay [minutes]` and `,zovos-stay guild`
use the shared town spells, now including Vigor for Augmentation.
T2 retains the Empathy walk instead of a second,
standalone Attunement walk. Run those routines and both hunt
profiles only while actively attending. The named stationary modes do not
travel or wait for resources; each cast needs a fresh manual start. They do
not start Performance. Follow the [stop checklist](combat-empath.md#stopping-t2-and-what-it-leaves-behind)
after an interruption.

## Safe-room self-healing checkpoint

A wound still stops a block; a script never decides to continue fighting or
travel because a wound *might* be minor. After a normal hunt return or a town
stop, verify the room and that T2, its children, and all casters are stopped.
Do **not** move an unsafe character just to reach a checkpoint. If bleeding,
stunned, engaged (including another adventurer), shocked, or deteriorating,
handle that emergency manually.

1. At the configured safe room (normally 851) or guild courtyard (5713),
   check `HEALTH`, `PERCEIVE HEALTH SELF`, active effects, resources and an
   empty prep slot. Confirm the exact, owned [diagnostic cassava root][root].
   `,zovos-recover check` sends only bounded diagnostics: it requires a fresh
   positive zero-shock result and complete `HEALTH` and self-perception replies.
   Full vitality alone is not a diagnosis. A dead/stunned/bleeding/poisoned/
   diseased character, stale prompt, creature, vital-part wound, internal
   wound, scar, multiple wounds, severity >3 on the Empath 1–13 scale,
   lodged item, parasite or unfamiliar wording is **not** a recovery trial.
2. For one confirmed fresh external hand/arm/leg wound, rehearse a **manual**
   [Heal Wounds][hw] on that exact limb at an already proven mana amount.
   Do not induce injury for testing. Verify your preparation message, full
   readiness, exact limb healing and then both diagnostics, including scars.
   Until ownership, replies, safe mana and this round trip are demonstrated
   in the actual frontend, leave `attended_recovery: false` in
   [the guild profile](../profiles/Zovos-guild.yaml). A review/deployment of a
   changed profile is separate approval, not part of a training block.
3. **Only after verification and explicit opt-in**, `,zovos-recover once`
   checks known HW and ≥80% mana/concentration, then prompts you to prepare
   your own HW at the proven amount. No cambrinth, harness or pre-existing
   prep. It waits at most 45 seconds for readiness, rechecks the same wound
   and severity, shock, empty held mana, slot, resources and room, and sends
   **one** limb-specific external cast. Each diagnostic/cast reply has a
   5–8 second bound; RT waits are separately bounded to eight seconds.
   Missing the healing receipt, remaining injury, new scar or uncertain reply
   leaves the trial unresolved, even if the spell seems to have worked.
4. Once armed, an interrupted or unconfirmed trial latches against another
   attempt **and against wrapped training**. Resolve it manually, inspect and
   release only a prep you own, then `,zovos-recover check` must see no
   significant injuries **and** a positive clean self-perception before
   clearing the latch. Never loop `once`, `healme`, or a scheduler restart.
   Even confirmed recovery only permits you to consider a fresh manual start.

**Why not start stock `healme`?** Installed DR-Scripts and the
[inspection pin][healme-source] agree: it loads shared `waggle_sets.healing`
(or `empath_healing`), **not** the `healme` set used by `healer`. It can tend
lodged items/parasites, heal vitals, retarget during prep, cast heal-over-time
and repeat the triage loop. `max_wounds_to_heal_between_perceives` limits a
batch, not total attempts. `severity` skips injuries *at or below* a threshold;
it is not an upper safety limit. It does not establish zero shock or require
a positive final diagnostic. Use it separately under direct supervision, not
as a bounded child. The checkpoint instead uses Lich's
[existing wound parsers][drch-source] inside a narrow recognized reply
envelope. `DRCH.perceive_health` can fall back to ordinary `HEALTH` on
*aching emptiness*; that is not evidence of zero shock or absence of internal
wounds. Here both diagnostics must match. The installed **Lich 5.25.1**
capture uses `use_fput: false` (single send), text lines and a raw `<prompt>`
terminator. Installed `healme`, `healer` and `plantheal` matched the
DR-Scripts inspection pin on 2026-12-04. The local root, visible clean
self-diagnosis envelope and a successful single cast have **not** been
verified in game. Refusing a different legitimate reply is preferable to guessing.

## Empathy: patient, plant or supplemental walk?

At the reported **842.87**, the gaps are **4.13** ranks to 847 (circle 141)
and **11.13** to 854 (142). Refresh `EXP EMPATHY` before choosing a method.
Prefer a consenting guild patient when one actually needs help; otherwise a
damaged, positively owned community plant if the following checks pass.
The guarded T2 health walk remains a supplemental measured alternative.
Do not create injuries, idle in a service loop, or assume that nominal
commands per minute mean higher learning.

**One patient:** In 5713, coordinate openly with the patient and other
Empaths. Confirm a consenting, named, living non-Empath, no active treatment
or conflicting/persistent link, and no unexpected condition or shock risk.
Verify your own fully healthy state and ability to clear the entire proposed
injury; never rely on reduction, redirection or a partial transfer to survive.
Manually `TOUCH <exact patient>` only with permission; read the *entire*
diagnosis. Reject severe or vital wounds, internals, scars, bleeding,
vitality, poison, disease, shock or uncertainty. No automatic patient search,
target selection, link, transfer, break, or `healer` startup.

For the conservative measured trial, start `,zovos-empathy patient 120`
before the transfer. If all checks pass, manually take **one** minor
external limb wound with the documented `TAKE <exact patient> <limb> PART
CAREFUL`. Even partial transfers can run wild. Watch each message; manually
`BREAK <exact patient>` promptly on trouble or to finish the ordinary link.
Verify transfer/link ended, both parties' conditions and then mark the
method done. Stopping the observer is **not** stopping a transfer. No next
patient until recovery is verified. If a deadline or danger occurs, prioritize
the patient and your own condition over the measurement.

[Unity and QUICK][patient-rules] are **not enabled**. QUICK increases speed
and potential experience but can accelerate an uncontrolled/full transfer.
Unity immediately assumes **all** injuries without redirection or reduction;
`BREAK` cannot undo that. The installed `healer` can use Unity and interleave
patients/vitality, so an empty friend list is not a reason to start it. Neither
method belongs in this trial; do not test Unity on an unverified or potentially
lethal patient. Demonstrating skill prerequisites does not demonstrate safety.

**Measuring one method:** `,zovos-empathy <method> [seconds]` (default 60,
max 600) starts no child and performs no gameplay training action. It does
require the exact root check and, for Empathy methods, fresh pre/post
diagnostics. For plant trials first run `,zovos-plant`, confirm ownership,
damage, remaining duration, and no patient using it; start the observer
**before** one manual TAP. `,send to zovos-empathy done` confirms the observed
action, not permission to do another. At a wound or 24/34 cutoff the timer
stops; only confirm completion if that one action actually succeeded.
Timeout, wrong room, another active trainer/caster, or unknown condition
is an interrupted trial. Do not disable a safety monitor to make a trial run.

| Method | What to compare |
| --- | --- |
| `patient`, `plant` | Empathy; compare with the existing logged `Empathy` health walk. Keep recovery and waiting-for-a-patient time separately when deciding overall efficiency. |
| `craft`, `workorder` | Engineering; one manually performed comparable craft or stationary work-order segment. Report material, difficulty, and **separate** travel/acquisition/turn-in overhead. Not a whole-order rate if those phases were excluded. |
| `augmentation`, `augmentation-trial`; `warding`, `warding-trial` | One manually performed baseline vs candidate cast in the magic room. Use separate labels; compare the same skill, safe mana and starting state. Never launch `zovos-stay` beside the observer. |

On `done`, the observer records **elapsed method time, rank/percent/mindstate
before and after, and the tuple at the highest sampled mindstate** in the
same private `DATA_DIR` v2 block log. It samples every half second, not every
server event. Refresh the skill display manually before the trial; skill
values are Lich's cache, not proof of exact field XP. No patient name or
game text is stored. Use `ruby tools\training_audit.rb blocks`: compare
`(peak − starting mindstate) / elapsed minutes` and permanent rank change
per hour across several **completed** comparable trials. Rank gain without
a mindstate rise may just be pool drain; near-full starts and interrupted
trials are poor evidence. No live comparison is claimed here.

## Community Vela'Tohr plant

**Offline verified:** `[Empaths' Guild, Courtyard Garden]` is Lich room
**5713** (game room UID **14002**, not the Lich ID). The pinned
[DragonRealms map mirror][map] matches the rich cedar arbor and exits on the
[guild room reference][guild]. The adjacent infirmary, 5992, is not the main
gathering room. The existing permanent `large vela'tohr plant` there in the
**courtyard** is **Ithrosie**, not a player-summoned plant. Confirm the room ID
with `,e echo Room.current&.id` before the first attended use.

The plant profile uses the installed `plantheal_settings` keys for same-room
prep, casting, maintenance and healing. `prep_room` and `focus_container` are
not set: no travel is needed and the owned focus and its storage are not
verified. `waggle_sets.plantheal` stages EV at **300 mana**, the spell minimum;
`hug_count: 1` is used as the manual trial's one-transfer cap, **not**
permission to HUG. `heal_past_ml: false` and an Empathy cutoff of **24/34**
apply before any transfer. The 15-second extra wait is a staged upstream
setting, not a substitute for the game's ready message.

Do **not** copy this profile into `Zovos-setup.yaml` or start `,plantheal` in
the guild. The installed script loads shared settings only, picks the first
plant noun, and may release/recast on an ambiguous HUG, or cast for others on
exit without a patient check. The installed `buff` also reads shared settings,
not the `plant` suffix. [zovos-plant](../scripts/custom/zovos-plant.lic) is a
read-only preflight; it does not claim to resolve shock, focus compatibility,
plant ownership, or whether someone is being healed.

1. **Check condition and ownership.** Run `,zovos-plant` and `HEALTH`. Stop if
   there is injury, bleeding, combat, a competing workflow, or unknown
   Empathy. Before casting EV, verify zero current [Empathic Shock][shock]
   (for example, `TOUCH MY CASSAVA ROOT` on a confirmed diagnostic root,
   looking for *brimming with unblemished vigor*). An old shock scar is not
   current shock; if the fresh result is unavailable, don't cast. Verify EV
   is known and identify the owned ritual focus with `FOCUS MY <exact item>`.
   Check its compatibility with Life/Mental Preparation and any required feat
   against [ritual focus rules][focus]. An owned cambrinth staff is not proof
   of a ritual focus. Record the verified selector under the EV entry's
   `focus` only after that check.
2. **Check the existing plant first.** `PERCEIVE SELF` for remaining EV
   duration; cross-check its location against where it was last cast and the
   current room/plant. `STUDY <exact plant>` must identify it as your own;
   `LOOK <exact plant>` checks damage. If all you can see is an ambiguous
   plant or thicket, do nothing. Never use bare `PLANT`/`THICKET` in this
   room. Ask present players whether healing is in progress; don't transfer,
   recast, or relocate while anyone is using the plant. If yours is healthy
   and active in place, leave it there.
3. **First deployment, only after step 1 and no existing plant to preserve.**
   While in 5713, manually `PREPARE EV 300`, invoke the confirmed ritual focus
   as its type requires, and wait for successful full preparation before
   `CAST`. Verify the new plant with `LOOK`/`STUDY` and verify duration with
   `PERCEIVE SELF`. Stop on an unexpected response; don't retry with more mana.
4. **Maintenance.** With a unique owned, damaged plant and no patient being
   healed, start with **one** `TAP <exact owned plant>`; verify the transfer
   text, your `HEALTH`, the plant's condition and `EXP EMPATHY`. Heal safely
   with known self-healing spells or attended `,healme`, then verify full
   recovery. End the trial after that transfer or when Empathy reaches 24,
   whichever comes first. Don't use TOUCH until the TAP trial is understood;
   don't enable HUG here. If the healthy plant remains in the courtyard,
   leave it. Redeploy at 300 only when genuinely absent, or for a deliberate
   manual relocation after confirming no patients and positive ownership.
   Recasting moves the plant but does not clear accumulated damage.

## Rage of the Clans tattoo

The installed trainer selects `combat_buff_waggle` over `buff_spells` when a
valid set is named. Neither current profile sets that override. Neither route
is used for Rage: installed `DRCA.prepare?` formats command, abbreviation and
mana together, `tattoo_tm` targets instead of supplying a special prep mode,
and the runestone path inserts `my`. Neither establishes all the required
preparation and failure postconditions. Do not add a regular `RAGE` entry
to either buff list.

[The tattoo plugin](../scripts/custom/combat-trainer-plugin-zovos-rage.rb)
uses the installed [combat-trainer plugin API][plugin] after each set of
combat processes, so Guardian Spirit, defensive buffs and healing get first
use of the casting slot. The first idle, safe opportunity is its initial
cast; later maintenance uses Lich's active-spell minutes. It only operates
for `construct t2` and `construct t2 sig`; no independent caster is started.
It checks concealment, the preparation slot, injury, the trainer's stop state,
and the existing mana/concentration floors. It queries [`MANA`][mana] before
invoking to confirm there is no held mana, then again before casting to verify
the exact harnessed amount. It sends bare `INVOKE TATTOO`, `HARNESS` for the
difference if positive, then `CAST` after confirmed prep and readiness.
None of the mutating commands retry. It never uses `PREPARE RAGE` or
adjusts mana automatically. A failure, shock warning, or matching backlash
or absorber response suspends tattoo attempts for that login and requests the
normal hunt/T2 shutdown. After an interruption check `HARNESS`, `HEALTH`, the
preparation slot, and tetrahedron condition before resuming.

- **Enable only after supervised proof.** Out of combat with T2 off, use
  `FOCUS TATTOO` and confirm spell and base preparation on Zovos's left
  palm. Make sure `HARNESS` shows no already-held mana. Verify the invoke,
  harness, fully prepared message, spell window, CAST, and remaining time
  with `PERCEIVE SELF`. Check reserve and absorber condition; no capacity is
  assumed, and not every backlash message is known. A bare `CAST` uses the
  spell's default group behavior, not an area cast.
- **Edit** [`rage_tattoo`](../profiles/Zovos-t2.yaml) with the verified
  `prep_mana`; set `prep_mana_verified: true` and `enabled: true` only after
  the successful conservative trial. `total_mana: 20` means **19** harnessed
  if base prep is **1**. The allowed total is 15–100 and cannot be below base
  prep; a value within that game range is not necessarily safe for Zovos.
  Leave `recast_minutes: 1`, or use `0` to wait for expiry. Redeploy only
  after preview and approval, with the old trainer stopped. For the first
  enabled trial, observe where in the rotation it casts. The installed
  hook runs synchronously: the trainer's normal loop cannot do other work
  during the bounded preparation wait. Do not enable it for a hunt that
  needs faster defensive responses. Never intentionally cause a backlash to test it.
- **Disable** with `enabled: false` and restart the trainer after deployment.
  If it has just failed, don't clear the login latch to keep training; first
  verify recovery and the failure cause, and use the disabled profile until
  the issue is understood.

The installed source was checked on Lich **5.25.1**; the earlier repository
source pin predates this local version. Recheck the plugin hooks, parser
spell-window text and recognized game replies after runtime updates. The
client cache, 1-mana base, actual safe casting cap and absorber response are
not verified in game.

## Combat training review

- The [last recorded snapshot](training-coverage-audit.md) showed Evasion
  **670**, Shield Usage **613**, and Parry Ability **559**, above the normal
  lachmate teaching band. Keep the existing shield and armor and Parry-first
  stance where a weapon supports it. The installed trainer ranks the
  remaining defenses by mindstate, then rank; ranged/offhand weapon stances
  keep Evasion and Shield available. Compare fresh per-leg mindstate gains;
  don't drop a reliable defense to chase a rank without a supervised trial.
- `dynamic_dance_skill` is supported, defaults off, and reevaluates the lowest
  learning/rank among selected eligible **weapon** skills every five seconds.
  It does not choose Shield, Parry or Evasion. Leave it off; a changing
  weapon during a defensive trial changes the available stances.
- Empath `construct` mode is not a per-target validation gate. Use
  `PERCEIVE <creature>` and require the no-life-essence response. Stop on
  unfamiliar or mixed targets; never enable `permashocked` as a workaround.
  The scuttler overlay retains its higher vitality floor, short duration and
  crowd monitor; none guarantees survival. The tattoo does not alter this
  target logic or the defense overlay.
- `manipulate_threshold` is left unset. Installed `ManipulateProcess` skips
  construct mode, filters known constructs, and disables itself on its shock
  response. It's not a training fix for these hunts. `Perc Health` uses
  `perc heal` in combat and can teach when it senses living beings; the
  dedicated T2 town health walk remains the better measurement. Check gains,
  not just command use.
- [The October 2, 2026 announcement][guardian-update] confirms that Empaths
  can heal their Guardian Spirits. The older spell article still says
  otherwise. Installed combat-trainer healing is self-healing, and no
  verified Guardian-specific heal workflow or command/ownership reply was
  found. Keep defensive Guardian Spirit unchanged; do not guess an order or
  auto-transfer a warrior's wounds. A manual trial needs the exact heal
  mechanism, a positively identified own summon, injury/transfer limits and
  observed result before automation is viable.

## Equipment audit

No new equipment activation, gear changes, item consumption or autostart
was added. Confirm each exact item and variant before use.

| Equipment | Verified behavior and what to check |
| --- | --- |
| Five mana-regeneration jewelry items | [Common regen mechanic][regen]: worn and atmospheric effect enabled, about 1% of max resource per 60-second pulse per standard device. `ATMOSPHERE LIST` inventories the AMS state; the hand-specific `ATMOSPHERE LEFTHAND`/`RIGHTHAND` toggles a confirmed held item. Don't mass-toggle. Exact selectors, simultaneous pulses/stacking and any variant caps remain unverified. These restore resources, not field experience directly. |
| Mistglass tetrahedron | [Neck-worn absorber][tetrahedron] for minor backlash and dampening; `LOOK`/`FOCUS MY TETRAHEDRON` can inspect condition. A dark absorber has no capacity. Its current capacity, exact absorption reply and actual protection remain unverified. No `CLEAN`, recharge or consumption. |
| Sanowret crystal | [Permanent Arcana trainer][crystal], requires concentration. `GAZE MY SANOWRET CRYSTAL` starts a lecture lasting roughly 30 seconds; `EXHALE MY SANOWRET CRYSTAL` is the alternative single-use command supported by installed `sanowret-crystal`. Wait for the lecture to finish/concentration to recover; no confirmed fixed cooldown for Zovos. Not run in combat or scheduled. |
| Biomechanical harvester spider | [Variant of the tarantula][spider]: `STUDY` reports identity/attunement, `TURN ... TO <skill>` selects a donor and `RUB` drains that skill's field XP into the matching bonus pool with some loss. Documented 10-minute cooldown and no same skillset twice in succession. Bonded without charges in the documented variant. `SHAKE` with metal consumes it; don't automate `RUB` or `SHAKE`. |
| Omnibus almanac | [Almanacs][almanac] use `STUDY MY <exact almanac>` on a shared 10-minute cooldown; some use `TURN ... TO <skill>`, others select randomly. Verify variant before using `almanac.lic` or any combat `Almanac` ability. Produces field experience; no verified charge limit for Zovos's exact copy. |
| Scholarship treatise | Installed `tome` has title-specific excerpts and cadence; an almanac-shaped treatise can be a different mechanic. Identify full description, `LOOK`/`READ` as documented for that title, and measure learning and cooldown. No exact title/charges established here; leave `tome` and `almanac` off for it. |
| Cambrinth staff | [Shared setup](../profiles/Zovos-setup.yaml) already uses the `khor'vela staff` at configured capacity **200**. Verify `FOCUS MY <exact staff>` for capacity and held/worn handling; ordinary `CHARGE ... <amount>` and `INVOKE` are managed by existing magic training. Charging practices Arcana; no finite item charges assumed, and the tattoo uses harnessing instead. |

[map]: https://github.com/elanthia-online/mapdb-backup-dr/blob/d08f582e6dd5799a3b6a7597e5ed7827cca57242/map_files/mapdb.json
[guild]: https://elanthipedia.play.net/Empath_Guildhall_(Crossing)
[shock]: https://elanthipedia.play.net/Empathic_Shock#Shock_Levels
[root]: https://elanthipedia.play.net/Item:Gnarled_cassava_root
[hw]: https://elanthipedia.play.net/Heal_Wounds#Syntax
[patient-rules]: https://elanthipedia.play.net/Empath_Healing
[drch-source]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/commons/common-healing.rb
[healme-source]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/healme.lic
[focus]: https://elanthipedia.play.net/Focus_(item)
[plugin]: https://github.com/elanthia-online/dr-scripts/wiki/Combat-Trainer-Plugins
[mana]: https://elanthipedia.play.net/Mana_command
[guardian-update]: https://drwiki.play.net/Post:Official-announcements_-_Winna_-_10/2/2026_-_16:27
[regen]: https://elanthipedia.play.net/Regeneration_Items
[tetrahedron]: https://elanthipedia.play.net/Item:Mistglass_tetrahedron
[crystal]: https://elanthipedia.play.net/Sanowret_crystal
[spider]: https://elanthipedia.play.net/Item:Steel_biomechanical_harvester_spider
[almanac]: https://elanthipedia.play.net/Almanac
