# Attended loot, lockbox, and cash maintenance

Nothing in this workflow authorizes unattended play, batch trap clearing,
automatic sales, or resumption after a stop. Do not start it during another
training, healing, casting, or travel script.

## What changed and why

The backpack census was field-checked; the new box and pouch commands have
**offline tests, not in-game validation**. An earlier report counted **35**
boxes in the fae-woven backpack at **Light Burden**; run a fresh report.

| Area | Effective behavior before | Effective behavior with this change |
|---|---|---|
| Combat loot | Both T2 lachmate legs used `LOOT ... TREASURE` and tried to stow loose gems. A full pouch could fill a hand, stall stows, and make the trainer discard a gem. | Keep `TREASURE` for coins and other configured loot. Both legs exclude the upstream gem nouns and disable autolooter gem transfers; loose gems are left for deliberate pickup. The box limit, encumbrance cutoff, and no-loot defense trial are unchanged. |
| Box handling | Shared `pick_live_boxes: false` runs reusable training boxes only. | T2 still counts only the backpack, handing off at 10/15/20. The **separate**, operator-started `,zovos-loot box process ID` can disarm, pick and open one eligible held box. Neither path discards anything. |
| Sales | T2 does not schedule sales; the shared `,sell-loot` is a separate manual start. Its selector is `my gem pouch`, not a confirmed unique purple pouch. | Automatic sales remain off. Use one isolated, positively identified pouch for sales; handle ambiguous, tied or collectible pouches by hand. |
| Bank | T2's `sell_loot_skip_bank: true` suppresses pre-hunt `restock`. Manual `,sell-loot` permits personal local banking with a three-silver reserve, no exchange. | `,zovos-loot` reports all three currencies. An explicit `,zovos-loot deposit ...` sends one exact teller deposit, preserves a configured currency-specific reserve, and verifies the receipt and on-hand delta. No exchange or withdrawal. |
| Encumbrance | No profile guard or before/after record. | Read-only checks before the T2 hunt block and after a confirmed safe return. Light Burden defaults to a handoff at those checkpoints. A recognized full/tie-required pouch requests the normal hunt stop. |

`hunting-buddy` checks its threshold before a leg and about once a minute
in combat; the map is **None = 0, Light Burden = 1, Somewhat Burdened = 2,
Burdened = 3, Heavy Burden = 4**; the full scale goes through 11.
Light Burden acquired in combat may not stop the next leg if both run
before the wrapper's safe-return check. The upstream stop is not a safety
guarantee: it finishes cleanup and retreats through normal hunt handling.
The installed helper can return `nil` on an unrecognized mid-hunt
encumbrance reply; treat any unexpected upstream exit as unsafe and verify
where you are. Neither the guard nor the deposit script moves or restarts
the character. There is deliberately no `hunting_info.after` sale:
upstream calls those hooks on some skipped or bleeding hunts.

## Start maintenance and clear the backlog

1. If training is active, use `,zovos-stop` and verify the hunt, trainer, and
   travel scripts end normally. Do not force-kill your way out of combat.
   In a clear room run `HEALTH` and confirm no current shock. If injured,
   recover first with a verified self-heal or attended `,healme`; repeat
   `HEALTH`. Stop if healing, gear, or mana is uncertain.
2. Run `,zovos-loot` from a clear, mapped room, standing and visible with
   no roundtime. If T2 stops before sending a loot query, this is not a
   new burden or box count. A guild courtyard with a thrall or pets can
   still have NPCs on Lich's creature list. At the configured safe return
   room (normally 851), only the read-only T2 hunt checks can tolerate the
   observed `morose Shadow Servant`, a [noncombat storage summon][servant].
   Lich must identify every NPC as that exact summon with server-reported
   status and no hostility history; a bare `Servant` noun is not enough.
   All other NPCs or uncertain identities still block. Standalone loot
   maintenance still requires a clear room. Move manually when safe; don't
   bypass the check by starting `hunting-buddy` directly. The report
   sends only bounded `ENCUMBRANCE`, `WEALTH`, and
   `RUMMAGE /B MY BACK` queries with the current profile. Check `EXP
   LOCKSMITHING` before and after deliberate clearance. The report does
   not call `pick`, count the separate scavenger's pack or portal, traverse
   nested bags, or interpret an unreadable bag as empty.
3. If your containers change, verify that `RUMMAGE /B MY BACK` still selects
   the fae-woven silk backpack before running the guard. If not, verify a
   unique worn selector in game before changing `box_source`. Confirm the
   worn black lockpick ring with `LOOK MY <exact ring>` and verify supplies
   and the intended lockpick before attempting a lock. Keep reusable
   trainers separate. Use `STORE LIST` to inspect existing routes. For
   future manual pickup, `STORE BOXES IN MY <verified worn bag>` sets the
   in-game route. Verify with `STORE BOXES` and a single attended `STOW BOX`.
   This does not turn on combat pickup.
4. Use the **one-box pass** below. Mindlock is not a reason to skip a safe
   backlog box. Keep the reusable trainer separate (`,locksmithing once`).
5. Re-run `,zovos-loot` after the batch. Compare starting and ending
   count, burden and cash; note skipped boxes and their reasons. Clear
   enough boxes or isolate them safely before any restart. Use `,kill
   zovos-loot` to cancel a check; if a deposit was already sent, verify
   `BALANCE` and `WEALTH` before any other transaction.

### One-box pass (no disposal)

| Command | What you authorize |
|---|---|
| `,zovos-loot box` | Verify the right-hand box against fresh `GLANCE`; show its current numeric ID. No trap action. |
| `,zovos-loot box identify 41` | Optional: identify a trap **once** on held ID 41, not disarm it. Identification itself carries risk. |
| `,zovos-loot box process 41` | Approve this box only: identify; at most one careful disarm of an eligible trap; wait for your pick; freshly check trap and lock; at most one careful pick; verify clearance before opening; inspect contents and stop. |
| `,zovos-loot box inspect 41` | One `LOOK IN` on that held ID. Does **not** open the box or infer empty from a failure. |

Replace `41` with the **current** ID, without `#`. In the configured
`safe_room`, alone, healthy, visible and standing, take **one** hunting box
from the verified backpack into the **right** hand. Use `INV SEARCH <box
noun>` and the exact direct-child item link to distinguish duplicates;
never choose a box from the ground, a trainer, or the portal. Leave the
left hand empty. Check `GLANCE` and `,zovos-loot box` against the item you
selected. Have a confirmed diagnostic [cassava root][root], a usable
loose lockpick and a clear room **before** authorizing `process`. Neither
the source census nor the material/noun alone establishes provenance.

When prompted, keep the same box in the right hand and put **one known
loose lockpick** in the left within 20 seconds. If your verified ring is
the source, [PULL MY <exact ring>][ring] by hand; verify the pick, or let
the wait expire. The script neither sorts nor refills a ring. `WITH
LOCKPICK` means use the held pick rather than silently selecting a belt
ring. A fresh `GLANCE`, unchanged IDs, another zero-shock check and positive
trap clearance are required after the handoff. No command is retried.
If a box, pick, diagnostic root, room, health, connection or reply changes
unexpectedly, the pass stops in place. `,kill zovos-loot` cancels; inspect
the actual hands and box before deciding anything else. It never tries to
return equipment, heal, resume, or pick up the next box on exit.

Only **laughing gas, frog rune and shadowling** in the **two easiest**
documented difficulty bands can trigger a careful disarm. The configured
`pick.trap_blacklist` still applies. Even these traps can affect the
character; no box is risk-free. Injurious, unknown, hard, or extra
mechanisms are **not** an invitation to retry. Already-disarmed needle
and acid descriptions are also recognized; active poison or acid is
not. A box with another trap or lock is left intact for another decision.
Take a rejected box to a trusted locksmith, rather than weakening the
checks for the entire backlog.

`LOOK IN #id` must give the game's explicit unfiltered empty reply or a
contents line for this box. **The script removes and discards nothing, even
when empty.** With an open box, take only identified coins/gems you approve,
one stack/item at a time. Confirm the cash change with `WEALTH`, and gem
placement in the intended untied pouch. Protect rare items and keep unknown
items inside. Use `box inspect ID` again after unloading. Keep the box;
any eventual disposal is a separate manual decision after fresh proof of
emptiness. Never treat a filtered `RUMMAGE /G` or an empty hand as proof.

**What remains unverified:** actual held IDs/short names and root on this
client; full trap/lock/RT wording and `#id` targeting for each verb; pick
handoff; room hazards; the first open and empty/nonempty replies. Do a
single attended trial. If a documented line comes with an unrecognized
prefix, extra appraisal number or additional text, the pass may stop.
Record **only the sanitized unfamiliar reply and the stage** to extend the
allowlist. Never promote a timeout, `Roundtime`, or missing identity to
success. This is separate from the already field-tested backpack census.

The installed `pick` takes `source=<container>` and `all` (ignore mindlock)
and uses `pick.picking_box_sources` or `picking_box_source` without a CLI
source. `use_lockpick_ring` does not prove which ring is used, and `pick` can
restock it unless `skip_lockpick_ring_refill` is set. `pick.tend_own_wounds`
starts upstream `tendme`, not verified Empath self-healing.
`fill_pouch_with_box`, `stop_pick_on_mindlock`, and `pick_live_boxes` are real
settings, but they do not make real-box processing safe. Failed identify,
blacklist or too-hard paths can discard unopened boxes if a stow fails or
no container is configured. The ordinary opened-box path can proceed from
looting to disposal without a fresh confirmed empty check. Do not use
`,pick all`, `quick`/`normal`/`careful` assumption modes, or enable
`pick_live_boxes` for this backlog.

## Sell first, then bank

- **Observed blocker:** `STORE GEMS` named `a purple gem pouch`; `LOOK MY
  PURPLE POUCH` said it **has been tied off** and `RUMMAGE /G` refused
  because it was closed. The seller's `my gem pouch` did not resolve.
  Tying is irreversible: individual gems cannot be recovered. A tied pouch
  may still accept gems; a storage route does not prove it is a usable
  empty, untied pouch. Do not `OPEN`, `UNTIE`, `COMBINE` or add gems to
  this pouch as a workaround.
- **New route:** inspect `STORE LIST` (including a potentially overriding
  CUSTOM route) and verify one differently named **worn, untied, open,
  empty** pouch. Manually approve `STORE GEMS IN MY <unique worn pouch>`;
  recheck `STORE GEMS`, then run `,zovos-loot pouch`. This read-only check
  joins the reported name to one fresh worn `INV SEARCH POUCH` row and its
  numeric link, inspects that exact object's exterior and `LOOK IN #id`.
  Duplicate names, missing links, tied/closed or unknown replies are
  blockers. Do not assume the verified ordinary-pouch exterior text applies
  to custom/lockable pouches. **Then test one inexpensive gem manually:**
  `STOW MY <exact held gem>`; verify that exact gem in `RUMMAGE /G MY
  <unique pouch>` and that the hand cleared. Do not run the empty-pouch
  check as a fullness meter afterward. [STORE][store] applies to STOW; the
  seller uses separate adjective/noun settings. Test the route before
  collecting gems by hand. Both default T2 hunt legs skip automated gem
  pickup via `loot_subtractions`, which [Lich applies][loot-settings]
  when building the trainer's floor loot list. Coins and ammunition remain
  eligible. The 46 distinct [gem selectors][loot-items] agreed between the
  pin and the installed data. Recheck installed `gem_nouns` after an upstream
  update. `autoloot_gems: false` separately disables container-to-pouch
  transfers in the trainer.
  The full-pouch reply beginning "You've already got a wealth of gems in
  there!" also requests the normal hunt stop. That is a fallback, not a
  way to interrupt the trainer's current stow pass or undo a drop. If
  replies loop, use `,zovos-stop` and verify the return.
- For maximum control in Crossing, sell ordinary gems individually to the
  confirmed gem buyer: `GET MY <exact gem> FROM MY <unique untied sale pouch>`
  then `SELL MY <held gem> TO <verified buyer>`. Confirm each sale. If the
  buyer is missing or a reply is unexpected, keep the loot and stop.
  `,sell-loot` is **not** a one-pouch or one-gem approval: it selects by
  noun, can travel, and can use `DEPOSIT ALL` then withdrawal for its reserve.
  Prefer manual sales and a guarded exact deposit. The existing profile
  opts out of bundles and exchange. No
  new bundle, metal, runestone, trap or kiosk seller is configured. Stored
  tied-pouch handling in `sell-loot` belongs to the separate trader/kiosk
  path, which can empty or discard pouches and is **not** enabled here.
  Do not run either the bulk seller or `sell-pouches` for this tied pouch.
- **Regular gem shop, trusted Trader:** agree on this one pouch, minimum
  price, tip and return of the pouch/proceeds **before** the transfer.
  Hold only the identified tied pouch, verify the Trader by name, and only
  on approval use `GIVE MY <unique pouch> TO <TraderName>`. Verify the
  offer; it can be `CANCEL`led before `ACCEPT` (30 seconds). Once accepted
  the Trader controls it. Have them appraise (`APPRAISE MY POUCH QUICK` is
  an estimate, not a quote; don't force open a tied pouch) and agree terms
  before they use `SELL POUCH` at the confirmed gem buyer; unlike a kiosk there
  is **no guaranteed confirm prompt**. Verify the proceeds in the agreed
  currency and returned pouch, not just a chat message. If no trusted
  Trader or acceptable terms, retain it. See [gem pouch][gem], [GIVE][give],
  and the [pinned seller command][seller].
- **Funded Trader kiosk (not the gem-shop clerk):** verify the exact
  crystalline kiosk in the room, use `STUDY KIOSK` for markup/markdown,
  and isolate the tied pouch in your right hand. With multiple kiosks use
  the confirmed ordinal consistently (`STUDY SECOND KIOSK`, `GIVE SECOND
  KIOSK`), or stop. **`GIVE KIOSK` once requests the quote.** Read the
  offer, including partial quantity/value; kiosks settle in **Kronars**
  regardless of province. Only to accept this exact price and item repeat
  the *same* `GIVE` within **10 seconds**; otherwise let it expire. No new
  offer on ambiguous output. Check the payout, `WEALTH`, and handback:
  “now lighter” means **partial**, not empty. Keep it if dry, refused,
  expired, partial or unclear. No unattended second GIVE. See [Prosperity
  in Absentia][kiosk] and [pinned kiosk implementation][sell-loot].
- A **financeable gem shop** is a separate third option. At a listed shop
  (e.g. Rossman's Landing), `ASK APPRAISER ABOUT FUNDING`; only if funded
  and you approve an outright sale of the sole identified held pouch,
  use `SELL POUCH` at the buyer. Confirm payout and pouch. Do **not** use
  `GIVE KIOSK` at a clerk or assume a financed shop in Crossing. No local
  buyer availability or quote has been field-verified. See [financing][].
- Run `,zovos-loot` again after sales. At a verified, attended personal
  teller (Crossing **1900** for Kronars, Riverhaven **7953** for Lirums, or
  Shard **19276** for Dokoras, from installed town data), use, for example,
  `,zovos-loot deposit 2 silver` only if you have that denomination and
  approve the amount. The command refuses uncertain results and won't
  automatically retry, travel, withdraw, exchange, or pay debts. Confirm the
  visible teller, `BALANCE`, the remaining travel funds and the new burden.
  It does not substitute other denominations if one is unavailable. Two
  separate approved deposits need two separate starts.
- Keep other currencies until you are already in the appropriate province,
  unless you authorize an exchange for a specific need. The installed
  Crossing exchanger shows a 5% fee. After any manual exchange, rerun
  `,zovos-loot`. If burden persists after banking, inspect the boxes,
  pouches, armor stack and supplies rather than looping trips or exchanging
  everything. Preserve weapons, armor, shields, foci, cambrinth, magical
  jewelry, training devices, scrolls, rare materials, collectibles and any
  unidentified item. The maintenance code does not handle any of those items.

Fresh `WEALTH` also shows provincial debts; don't confuse them with held
balances. `RECALL WARRANT` checks wanted status separately. No current
balances, warrants, travel restrictions or deposit failures tied to the
reported debts in Zoluren, Therengia, Ilithi and Qi were verified. If you
separately approve a payment, use `PAY` to locate the collection office,
then `PAY <approved amount>` there with the correct local cash. Recheck
`WEALTH`. `BANK DEBT` can use paid runners depending on account type; the
project never invokes it. Background `training-manager` sales, cross-province
trips, and automatic debt handling are not part of this setup.

## Burden spells, portal, and restart

Check `SPELLS` and the active-spell display first. [Ease Burden][] is a
scroll-only spell; [Vigor][] is an Empath Strength/Agility buff. Neither is
added without confirming it is known and useful. For an approved trial,
take `ENCUMBRANCE` readings with unchanged inventory before and after a
supervised cast. Then compare a reading without the buff after maintenance.
Do not treat spell-assisted `None` as evidence that inventory is lighter.

The reported [sungold eddy][] is documented at 10 stones with a base
18×13×9, 1,700-stone capacity. The referenced [eddy mechanics][] store
contents off-character (normally 250 items, expandable), so contents do not
count toward carried burden. `STUDY MY EDDY`, `LOOK IN MY PORTAL`,
`INVENTORY MY EDDY` and `COUNT MY EDDY` are inspection commands. Documented
`PUT <item> IN MY PORTAL` / `GET <item> FROM MY PORTAL` differ from `GET ...
FROM MY EDDY`. Ordinary Lich equipment selection does not verify this
off-character inventory/retrieval path. Do not add it to combat storage or
probe with valuables. On failure, stop and leave storage alone. Keep needed
gear, ammunition, healing tools and foci accessible. After approved trials,
only inactive gear should be considered for manual storage.

Only when health, zero current shock, mana, room, hands, pouch, cash, and
burden are verified should you manually restart `,t2 t2`. Community plant
and stationary magic remain [separate attended workflows](empath-workflows.md);
the guard does not redeploy the plant, own the casting slot, or change ROTC,
Guardian Spirit, defense, or weapon rotation.

## Tune, disable, or revert

Edit [`Zovos-t2.yaml`](../profiles/Zovos-t2.yaml), preview, then deploy only
with separate approval. `loot_maintenance.pause_at_encumbrance` is the
before/after handoff level; each hunt's upstream `stop_on_encumbrance` is
the combat cutoff. `box_thresholds` is an increasing list
`[maintenance, priority, maximum]`, effective only with a verified
`box_source`; `cash_reserve_copper` is per currency (300 copper = three
silver; raise it if transport or supplies need more). The manual legacy
`sell-loot` reserve remains `sell_loot_money_on_hand` in the
[shared setup](../profiles/Zovos-setup.yaml) and changes independently.
Set `loot_maintenance.enabled: false` to disable the wrapper checks and
remove both `stop_on_encumbrance` lines to remove the upstream combat
cutoff. No new settings or state are written in game by this change.
[Managed rollback](installation.md#deploy-back-up-and-restore) restores the
previous managed files after deployment; do not revert unrelated work.
`loot_maintenance` is read by this project, not by upstream `validate`.

## Evidence and private timing

Each valid standalone invocation on a DR character records its **observed
script runtime only** (`maintenance_session`, `duration_s`, `maintenance_s`,
operation and stop reason) in the bounded private `zovos-train-<Name>.jsonl`
when Lich `DATA_DIR` is available. No item IDs, raw responses, amounts or
inventory are recorded. This is not total time spent selling through a
Trader or doing manual work between invocations, or proof of success.

Compared installed Lich **5.25.1** and local scripts with the repository's
[pinned sources](upstream-reference.md): [pick stages and unsafe disposal][pick],
[picking outcomes][picking], [single-send capture][capture],
[inventory search and placement freshness][inv-parser], [trainer STOW][trainer],
[GLANCE][glance], [LOOK IN][look], [lock difficulty and trap descriptions][locks],
[PICK/held pick syntax][pick-command], and [complete cleared-trap wording][clear].
The installed `sell-loot` has additional ID-based pouch selection and
partial-handback handling beyond the pin; **neither version** is used by
maintenance. These references and offline mocks are not an attended field test.

[pick]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/pick.lic
[picking]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/data/base-picking.yaml
[capture]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/util/util.rb
[inv-parser]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/drinfomon/drparser.rb
[trainer]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/combat-trainer.lic
[loot-settings]: https://github.com/elanthia-online/lich-5/blob/a67fe48358cfb6142a3816fd0d254aee09b0e485/lib/dragonrealms/dependency/settings_config.rb#L38-L52
[loot-items]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/data/base-items.yaml#L82-L129
[servant]: https://elanthipedia.play.net/index.php?title=Shadow_Servant&oldid=689762
[sell-loot]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/sell-loot.lic
[seller]: https://github.com/elanthia-online/dr-scripts/blob/3f9f78a1f35de268f808110c71dda57953e6de80/sell-pouches.lic
[root]: https://elanthipedia.play.net/Item:Gnarled_cassava_root
[ring]: https://elanthipedia.play.net/Lockpick_rings
[glance]: https://elanthipedia.play.net/Glance_command
[look]: https://elanthipedia.play.net/Look_command
[locks]: https://elanthipedia.play.net/Locksmithing_skill
[pick-command]: https://elanthipedia.play.net/Pick_command
[clear]: https://github.com/Tirost/DR-Genie-Scripts/blob/9170fd2a07138316e67265f39780fa81c9c805c7/disarm.cmd
[gem]: https://elanthipedia.play.net/Gem_pouch
[store]: https://elanthipedia.play.net/Store_command
[give]: https://elanthipedia.play.net/Give_command
[kiosk]: https://elanthipedia.play.net/Prosperity_in_Absentia#NOTES
[financing]: https://elanthipedia.play.net/Shop_financing#Financeable_gem_shops
[Ease Burden]: https://elanthipedia.play.net/Ease_Burden
[Vigor]: https://elanthipedia.play.net/Vigor
[sungold eddy]: https://elanthipedia.play.net/Item:Effervescent_eddy_of_honey-hued_light_captured_by_a_sungold_frame
[eddy mechanics]: https://elanthipedia.play.net/Item:Swirling_eddy_of_incandescent_light_bound_by_a_gold-striated_coralite_frame
