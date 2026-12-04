# Attended Empath workflows

These are separate entry points, not scheduled extensions to T2. Stay at the
keyboard, verify `HEALTH` and current shock before training, and stop if you
cannot respond. Do not autostart, resume on reconnect, or run two workflows that
control movement or casting. Commands below use Genie's Lich prefix (`,`).

| Workflow | Start | Stop |
| --- | --- | --- |
| Combat rotation ([T2](../profiles/Zovos-t2.yaml) and [signature leg](../profiles/Zovos-sig.yaml)) | `,t2 t2` after the [hunt preflight](live-validation.md#4-one-hunt-by-hand-watched-throughout) | `,zovos-stop`; emergency `,kill t2`, then verify child scripts stopped and get clear manually |
| [Defensive backtraining](../profiles/Zovos-def.yaml) | `,hunting-buddy def`, not `,hunting-buddy t2 def`; separately approved scuttler trial, not the default hunt | `,e $HUNTING_BUDDY.stop_hunting`; emergency `,kill hunting-buddy` stops in place |
| [Community plant](../profiles/Zovos-plant.yaml) | On site, `,zovos-plant`, then follow the manual procedure below | Preflight exits on its own. Do not send the next action. If you prepared EV but haven't cast, `RELEASE SPELL` only if that prep is yours; `,kill healme` cancels a supervised self-heal if needed |
| [Stationary guild](../profiles/Zovos-guild.yaml) | In Crossing's Empath courtyard, `,zovos-stay guild`; one native training cast. Play manually only if appropriate for the room | Exits after one cast; `,kill zovos-stay` to cancel. Stop before plant work or when the room needs quiet for patients |
| [Stationary magic only](../profiles/Zovos-magic.yaml) | At the usual magic-training room (851), `,zovos-stay magic`; one native training cast, no Performance | Exits after one cast or when goals are met; `,kill zovos-stay` to cancel |

The original room-agnostic `,zovos-stay [minutes]`, shared town magic settings,
and T2 schedule are unchanged. Run those legacy routines and both hunt
profiles only while actively attending. The named stationary modes do not
travel or wait for resources; each cast needs a fresh manual start. They do
not start Performance. Follow the [stop checklist](combat-empath.md#stopping-t2-and-what-it-leaves-behind)
after an interruption.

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
[focus]: https://elanthipedia.play.net/Focus_(item)
[plugin]: https://github.com/elanthia-online/dr-scripts/wiki/Combat-Trainer-Plugins
[mana]: https://elanthipedia.play.net/Mana_command
[guardian-update]: https://drwiki.play.net/Post:Official-announcements_-_Winna_-_10/2/2026_-_16:27
[regen]: https://elanthipedia.play.net/Regeneration_Items
[tetrahedron]: https://elanthipedia.play.net/Item:Mistglass_tetrahedron
[crystal]: https://elanthipedia.play.net/Sanowret_crystal
[spider]: https://elanthipedia.play.net/Item:Steel_biomechanical_harvester_spider
[almanac]: https://elanthipedia.play.net/Almanac
