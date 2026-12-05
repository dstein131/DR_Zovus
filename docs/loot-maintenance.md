# Attended loot, lockbox, and cash maintenance

Nothing in this workflow authorizes unattended play, hands-free trap clearing,
automatic sales, or resumption after a stop. Do not start it during another
training, healing, casting, or travel script.

## What changed and why

The local managed install and repository were inspected against Lich 5.25.1.
No current training-summary file was found under the installed data root; the
reported backlog and balances are not a measured live baseline.

| Area | Effective behavior before | Effective behavior with this change |
|---|---|---|
| Combat loot | Both T2 lachmate legs pick up treasure. `box_loot_limit: 0` prevents pickup of recognized boxes; the existing backlog is not proof that these legs keep adding to it. The defensive trial does not loot. | Same. Both T2 legs now use upstream `stop_on_encumbrance: 2` (Somewhat Burdened or worse). |
| Box handling | Shared `pick_live_boxes: false` runs reusable training boxes only. | Same. `,zovos-loot` and the T2 wrapper count the fae-woven silk backpack only. The wrapper stops for a maintenance handoff at 10 boxes, reports priority at 15 and maximum at 20. No box is opened or discarded by the guard. |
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
2. Run `,zovos-loot`. It sends only bounded `ENCUMBRANCE`, `WEALTH`, and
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
4. For each positively identified hunting box, use `GET MY <exact box>
   FROM MY <verified bag>`, `DISARM MY <held box> IDENTIFY`, then
   `DISARM MY <held box> CAREFUL` only if you recognize the trap and it is
   comfortably within skill. Identify the lock with `PICK MY <held box>
   IDENTIFY`, and `PICK MY <held box> CAREFUL` only after a clear trap result
   and safe lock difficulty. Re-identify if the game signals another trap
   or lock. On difficulty, ambiguity, a missing pick or failure, set the
   exact box aside **intact**; do not loop or skip identification. If a trap
   injures you, stop handling boxes and heal in safety. Use `OPEN MY <held
   box>` and `LOOK IN MY <held box>`; retrieve verified coins and gems
   individually, and protect everything else. Dispose of a box manually
   only after a fresh `LOOK IN` positively confirms it is empty and you
   approve disposal. In deliberate clearance mindlock is not a reason to
   leave a **safe** box unopened; in training only, use `,locksmithing once`
   for the reusable trainer when no live boxes need attention.
5. Re-run `,zovos-loot` after the batch. Compare starting and ending
   count, burden and cash; note skipped boxes and their reasons. Clear
   enough boxes or isolate them safely before any restart. Use `,kill
   zovos-loot` to cancel a check; if a deposit was already sent, verify
   `BALANCE` and `WEALTH` before any other transaction.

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

- Inspect the worn pouch with `LOOK IN MY <unique pouch>` and
  `RUMMAGE /G MY <unique pouch>`. `STORE LIST` and `STORE GEMS` inspect the
  routing; manually set `STORE GEMS IN MY <unique worn pouch>` only after
  confirming identity and room for ordinary gems. Multiple purple pouches
  are not interchangeable. Do not configure `purple pouch` as a reusable
  seller selector. Do not sell unknown gems or pouches. At a full/ambiguous
  pouch, stop and replace it by hand with a positively identified empty
  one, keeping the old one until it can be inspected. Do not auto-tie,
  auto-buy or empty a nested container.
- For maximum control in Crossing, sell ordinary gems individually to the
  confirmed gem buyer: `GET MY <exact gem> FROM MY <unique untied sale pouch>`
  then `SELL MY <held gem> TO <verified buyer>`. Confirm each sale. If the
  buyer is missing or a reply is unexpected, keep the loot and stop. If
  you **explicitly approve all the contents for sale**, the existing
  `,sell-loot` (or `,sell-loot 3 silver`) is available after verifying that
  `my gem pouch` unambiguously selects that one sale pouch. It selects by
  noun, can travel, and uses `DEPOSIT ALL` then withdrawal for its reserve;
  prefer manual sales and a guarded exact deposit if short on cash or unsure
  about the bank. The existing profile opts out of bundles and exchange. No
  new bundle, metal, runestone, trap or kiosk seller is configured. Stored
  tied-pouch handling in `sell-loot` belongs to the separate trader/kiosk
  path, which can empty or discard pouches and is **not** enabled here.
  Leave tied, protected and collectible pouches alone until their exact
  contents and a sale preserving what you want to keep are verified.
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

[Ease Burden]: https://elanthipedia.play.net/Ease_Burden
[Vigor]: https://elanthipedia.play.net/Vigor
[sungold eddy]: https://elanthipedia.play.net/Item:Effervescent_eddy_of_honey-hued_light_captured_by_a_sungold_frame
[eddy mechanics]: https://elanthipedia.play.net/Item:Swirling_eddy_of_incandescent_light_bound_by_a_gold-striated_coralite_frame
