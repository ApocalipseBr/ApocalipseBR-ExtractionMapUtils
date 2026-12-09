# Player market and radio operator

Status: implemented; awaiting dedicated-server/client validation. Created
2026-11-11. The debit backend is reported implemented by the user. The matching
seller-credit endpoint described below must exist before seller wallet payments
can be confirmed. No backend implementation was changed in this work.

Persistence update: [wallet entities](wallet-entity-persistence.md) replace native
GlobalModData writes with atomic record mutations scoped to
`game_runtime.mod_data`. Interrupted posts retain their token. V54, the updated
Java bridge, pack facade and wallet must be deployed together with both game
instances stopped during conversion; V50 projections become historical archives.

## Player interaction

Expired-stock **Gerenciar** opens its context menu at the current screen
cursor. See the [cursor placement hotfix](../hotfixes/wallet-context-menu-cursor.md).

Use **Abrir carteira** on an accessible two-way radio, then press **Sintonizar**.
Players can open the Wallet and use the market with the radio turned off or
without a battery. The player calls the Rede do Mercado with their deterministic
sector. Static plays while tuning; after the server validates the radio, a short
handshake finishes and the operator acknowledges. The operator's snapshot
portrait appears in the radio display. This contact is a presentation of the
player market; it contributes no NPC stock. [Operator contacts and gossip](wallet-market-operators.md)
select SPARKS or IRON ECHO on the server, retain the assignment for ten minutes
of market inactivity across closing/reconnects, and transmit rendered PTBR lines
from startup-loaded database pools. The operator name appears in the display
and transcript. Server restart clears the in-memory contact assignments.

The operator screen shows **Ver mercado**, **Vender um item**, and **Meus itens
expirados** beside the portrait. Each button opens page one of its corresponding
view. The buttons are visible when connected and return after closing the item
preview. Compact radios can use shorter button labels with the full text in a
tooltip.

The six physical keys use their existing skin positions.

| Key | Offline | Connected |
| --- | --- | --- |
| 1 | Sintonizar | Comprar / Anunciar / Gerenciar expired stock |
| 2 | Visual | Buscar por nome |
| 3 | Anterior, disabled | Previous page |
| 4 | Próxima, disabled | Next page |
| 5 | Limpar busca, disabled | Limpar busca, enabled when a filter is active |
| 6 | Encerrar | Hang up and close |

Clicking a market listing, or pressing **Comprar** with a listing selected,
opens its preview and a quantity field in the transcript strip. The quantity
cannot exceed the listing's available stock. **Comprar** in the strip sends
the purchase, and **Fechar** dismisses both the preview and the quantity field.
Clicking a backpack item, or pressing **Anunciar** with an item selected,
opens the item preview and puts a
quantity field in the transcript strip. Confirm the quantity with **OK** to
enter the price **per unit** in the same field. Confirm the price to post.
**X** cancels the draft and reveals the transcript. **Fechar** also closes
the item preview. The transcript continues to collect messages during entry.

The inventory view excludes equipped items, the radio in use, and containers that still hold
other items; contents of carried bags are enumerated to a bounded depth. A page
contains at most six item groups/listings. Listings show names, deterministic
cargo codes, available quantity and unit price. Currency comes from the wallet;
network/backend details and internal errors are not shown in the market flow.

Every accepted post and buy action queues a player transmission with cargo code,
quantity and sector. Operator acknowledgments follow authoritative responses;
"credits confirmed / drone dispatched" only follows a successful debit and
durably queued delivery. Delivery/pickup ETA is spoken once per courier job;
later ETA syncs update text without repeated chatter. Page requests allow one
short player/operator exchange per five seconds, with actual navigation paced
at 350 ms. Silent purchase-status polling does not produce gossip. Lines are
spaced 1.4 seconds apart and the outgoing queue remains bounded at 24 lines.
The former last-message strip holds the scrollable, wrapped transcript of
player, operator and drone lines emitted during the open session. Words and
cargo references stay together when they fit on a line. See the
[transcript wrapping hotfix](../hotfixes/wallet-transcript-word-wrap.md). Scroll over
the strip to read older messages. It follows new messages while at the bottom
and keeps the existing offset while reading older messages. Resizing or changing
skins rewraps the transcript, and closing the session releases its history.
Native player and radio text remains available. Drone manifests use their own three-second
spacing, as described in the [courier guide](wallet-courier-delivery.md). All captions, dialogs,
and player request speech use PTBR keys with matching EN/PTBR fallback catalogs.
Operator responses are selected and rendered on the server from PTBR gossip
pools. Page references encode the view with MER, EXP or MOC followed by the
zero-padded page number, such as MER-003. Item requests retain cargo and sector
references and now also identify the current coded bulletin.

Cargo code: `CARGA-` plus a five-digit hash of the full item type, rolling
`n=(n*31+byte)%100000`. Sector: `Sxxx-yyy-Nz`, using 100-tile grid coordinates and
the native square's floor. These are deterministic display codes; actual item,
listing and transaction identifiers remain authoritative server values.

Examples (with the translated values substituted at runtime):

> SPARKS, registrar CARGA-01234, 2 unidades, referência MOC-001, setor S012-034-N0.
> Solicito coleta. Câmbio.

> Fechado! CARGA-01234, 2 unidades registradas. Coleta agrupada, referência MOC-001.

## Ownership and trade lifecycle

`MarketProtocol.lua` owns shared display codes and bounds. `MarketService.lua`
owns radio sessions, paginated server inventory, listings, reservations, exact
item custody and seller-credit obligations. `MarketController.lua` accepts only
market intents and dispatches bounded work on normal and paused ticks.
`MarketClient.lua` owns client correlation, pending requests and roleplay queues;
`RadioDialogue.lua`, `OperatorPortrait.lua`, and `UI/MarketPanel.lua` provide
speech, the animated portrait, audio and controls. `RadioMarketController.lua`
attaches these to the existing wallet windows without a RadioTraders dependency.

The native server command supplies the player. Tune and subsequent page/post/buy
requests resolve the actual inventory/world/vehicle radio and verify its two-way
capability and proximity or ownership. The server derives the character identity;
client identity, buyer prices, fulfillment item types and balances are ignored.
Server-side admission limits reject rapid commands. A radio session lasts at most
30 minutes without activity. MarketStatus is private to the authenticated buyer.

Posting records a pending listing, calls the existing immediate pickup/custody
service, then publishes only after the native save blobs are held. Native item
IDs and same-type checks are server-owned; equipped items and overlapping
container payloads are rejected. Pickup drones aggregate through the existing
courier service. The pickup animation does not remove items again. A custody
record marked `market` cannot be republished as a fresh held post.

Buying reserves exact listing units on the server before attempting payment.
Competing buyers cannot reserve the same units. The quote uses the stored unit
price and preserves the exact native item-save blob for each unit. The durable
reservation includes buyer identity and the square at the buy request. After
confirmed debit, the existing courier queues delivery there, independently of
the player remaining online. Delivery decodes the original items, retaining
condition, quality, remaining uses, attachments and other native saved state.
A market purchase or expired-item recovery requires a valid original snapshot
for every unit. See the
[exact-item fulfillment hotfix](../hotfixes/wallet-exact-item-fulfillment.md).
A failed debit releases the reservation. Ambiguous debit
results keep it reserved until idempotent reconciliation.

**Self-purchases are explicitly enabled for testing.** The ordinary debit,
delivery and seller-credit paths all apply, even when seller and buyer match.
The same 10% sale fee applies to self-purchases.

Listings and transaction metadata are persisted as independently keyed records
through atomic mutation batches. Active indices are reconstructed on startup
and separate collecting listings, open listings,
unsettled purchases and unpaid credits from retained history. Up to four listing
recoveries and four transaction reconciliations run per update, with one seller
credit admission attempt. The existing purchase/courier capacities remain; open
plus collecting listings in the legacy local market are capped at 2048.
With V60 the bulletin is shared while courier and payment work remain tied
to the requesting world. See [cross-server player market](wallet-cross-server-market.md).

Post/buy retries use the same client token. Business intent mutations commit
before removal/payment; unchanged HTTP admission retries issue no SQL writes. Reservations that survive a restart before debit admission can
resume without a live player. Seller payouts have separate immutable keys and
remain pending until acknowledged. Native chunk/player saves cannot share the
wallet SQL transaction: the existing arbitrary-crash atomicity limitation in
the [courier guide](wallet-courier-delivery.md) remains.

## Listing expiry, recovery, fees and search

Status: implemented; awaiting in-game multiplayer validation. Updated 2026-11-12.

The [2026-11-14 unsold-listing hotfix](../hotfixes/wallet-unsold-listing-expiry.md)
initializes canonical market collections independently after database reload.
Listings with no purchase transactions or seller-credit history can rebuild
their expired index and enter the existing recovery/repost flow. Lua regression
coverage includes actual record-loader reconstruction through a mocked transport.

Each new listing remains public for **7 real-world days**, starting when its exact
items enter market custody. `getTimestampMs()` is epoch wall-clock time
(`LuaManager.java`, `getTimestampMs()` delegates to `System.currentTimeMillis()`),
so offline server time counts. The 500 ms market tick delists expired stock;
buy requests also enforce the deadline, including requests from stale pages.
Existing listings with a saved deadline keep it. Legacy listings without a
deadline use their stored publication or creation time.
Those at least 7 days old expire on access or update.

On the connected operator screen, open **Meus itens expirados** and click a
listing. The preview opens and **Republicar** and **Recuperar** appear in the
transcript strip. Selecting an action or closing the preview brings back the
transcript. The **Gerenciar** key also opens the existing action menu.

- **Recuperar itens**: return all remaining unsold units by the existing courier
  to the seller's server-captured current square, retaining native item blobs.
- **Republicar por 7 dias**: publish the remaining units at the existing unit price
  for another full 7 days, without another pickup or an upfront fee.

In shared mode the seller's server-derived Steam account can see and manage
expired stock. The legacy local market uses the seller's character ID.
After a successful repost or recovery, the client automatically refreshes the
current expired page and preserves its search filter. Automatic refreshes wait
350 ms after acknowledgment and retry silently if server admission returns
`WAIT`; see the [refresh hotfix](../hotfixes/wallet-repost-expired-refresh.md).
Expired items remain in custody indefinitely until managed; no inventory is
silently destroyed. Outstanding buyer reservations must settle before the seller
can manage that listing. Purchases reserved before expiry may finish afterward;
a failed payment releases units into expired custody rather than reopening them.
Sold or returned units cannot be reclaimed. Return intents, courier receipts and
repost acknowledgments are persisted, and same-token retries cannot duplicate
items or repeatedly extend a listing's deadline. Pending returns resume on the
server after restart without needing a connected seller, including courier-queue
backpressure. The legacy local market limits active listings to 2048.

On completed sales the buyer pays the listed gross amount. The seller receives
`gross - floor(gross * 10 / 100)` wallet credits. Rounding is per completed
purchase, in whole credits: gross 30 gives fee 3 / proceeds 27; gross 19 gives fee
1 / proceeds 18; a gross below 10 has a zero whole-credit fee. Posting, expiry,
recovery, reposting and failed purchases incur no fee. The transaction records
`fee` and `proceeds`, while the durable seller-credit obligation uses net proceeds
and its existing immutable idempotency key. Previously recorded credits are not
rewritten. This does not change the backend credit/debit contract.

Name search is server-side literal substring matching, applied **before
pagination** to market, inventory and expired-item views. It ignores ASCII letter
case, preserves the query across navigation/refresh, resets to page 1 for a new
search, and accepts at most 100 bytes without control characters. Clearing search
restores page one of the current view. Matching includes stored names and exact item types whose display names match
the search in the client's installed item definitions. The client uses the same
name resolver as the list and sends at most 512 types and 24,000 ASCII bytes per
query. Overly broad searches ask for a more specific term. An updated Java bridge
is required for localized matches in shared catalog views. See the
[cross-server market guide](wallet-cross-server-market.md).

Inspection of installed RadioTraders Workshop `3807707103` found
`42/media/lua/shared/RadioTraders/RT_Advanced.lua:A.findItems` filtering item
script definitions by include/exclude hashes and a callback. No player-facing
name-search UI was found in its Lua code. Wallet search is independent of that
helper and does not add a RadioTraders dependency. New controls/messages use the
existing EN and PTBR `UI.json` catalogs with the existing PTBR fallback policy.

## Item icons and inspection

Market, backpack and expired-stock rows show the installed item's icon beside
its name, cargo code, quantity and price. The client resolves the full item
type already sent by the server. Missing client definitions show a question
mark, and the row remains available for its normal actions. When the server
name contains a raw item ID, the client substitutes the installed item's
display name and preserves condition tags. If no display name is available,
the client splits the ID into readable words. See the
[item name hotfix](../hotfixes/wallet-modded-item-names.md).

Selecting a row with the mouse opens its details in the radio display.
**Fechar** in the upper-right corner returns to the operator screen and keeps
the market session and selected row. Use the wheel to scroll the details and Shift+wheel to pan a wide tooltip. The
display uses the native inventory detail renderer on a temporary item created
locally from its script definition. It shows base item stats. Condition,
contents, attachments and other state specific to listed copies remain in
the server's custody records and are unavailable to the preview.

Build 42's `ISInventoryPane.lua` opens `ISToolTipInv` on hover. That widget calls
`InventoryItem:DoTooltip(ObjectTooltip)`, the same renderer used by
`UI/MarketItemPreview.lua` for the click preview.

Verification (2026-12-09) from the repository root

- `npm exec --yes --package=fengari-node-cli -- fengari tests/wallet-market-client.lua`
  passed 74 checks with native widget stubs. New coverage includes icons in all
  three views, exact-type lookup, fallback icons, preview rendering and
  scrolling, layout reflow and clearing stale previews, and transcript placement
  and scroll height.
- The same command with `tests/wallet-market.lua`, `tests/wallet-radio-ui.lua`
  and `tests/wallet-courier-client.lua` passed 107, 67 and 24 checks respectively.
- `py -3 tests/wallet-translations.py` and `git diff --check` passed.
  Native clipping, tooltip readability and both radio skins still need
  an in-game pass.

Preview close verification (2026-12-09) used the same commands above. The
market client harness passed 81 checks and the radio UI harness passed 67.
The new checks cover button placement, dismissal, reopening, and restoring
the operator display without a network request. In-game placement remains
unverified.

Operator controls verification (2026-12-09) used the same commands above.
The market client harness passed 98 checks. New coverage includes the three
operator choices, direct search and clear, the current view and page after
clearing, and short labels in a compact handheld layout. The radio UI harness
passed 67 checks, the market service passed 110, and catalog validation passed.
The button layout still needs an in-game check.

Inline selling verification (2026-12-09) used `tests/wallet-market-client.lua`
to exercise the quantity and price steps, invalid values, compact reflow,
cancellation, transcript restoration, stale drafts and a single post after the
final confirmation. The server applies the existing quantity and price limits.
The live layout still needs an in-game check.

Inline buying and localized search verification (2026-12-09) used
`tests/wallet-market-client.lua` (124 checks), `tests/wallet-market.lua` (117),
`tests/wallet-entity-store.lua` (54 in the full harness) and
`tests/wallet-translations.py`. These cover quantity bounds, one purchase
submission, restoring the transcript, a localized search for an item outside
the current page, and retaining the filter through navigation and refresh.
The updated bridge passed its Java parser tests and an isolated PostgreSQL
query check. Live radio layout and shared-server rollout remain unverified.

Expired-stock buttons verification (2026-12-09) used the market client harness.
Coverage includes opening both inline actions, closing without a request,
preventing repeated submissions, and sending repost and recovery with the
selected listing ID. The in-game radio layout remains unverified.

## Radio access without power

The 2026-12-09 change uses `MarketService.lua`'s existing device resolver for
tuning and all subsequent market requests. It accepts an accessible two-way
radio regardless of power. The client leaves the physical device's state as is.
The EN and PTBR prompts say to tune in, and the operator category
`error_device_access` supplies current guidance when the player loses access.
See the [operator pool categories](wallet-market-operators.md).

From the repository root, run `npm exec --yes --package=fengari-node-cli -- fengari tests/<name>.lua`.
`wallet-market` passed 110 checks, including tuning and trading while off,
continuing after switching off, and rejecting one-way and other players' radios.
`wallet-radio-access` passed 27 checks, including balance-window access while off.
`wallet-operators` passed 106 checks. `py -3 tests/wallet-translations.py` and
`git diff --check` passed. These checks use mocked engine boundaries.

## Seller-credit backend contract

The existing debit route/body remain unchanged. New Java alias:
`ApocBrApiBridge.CHARACTER_CREDIT`.

```http
POST /api/v1/game/characters/{sellerRuntimeUuid}/credit?sourceServerId=2&steamId=76561198000000001
X-API-Key: <existing server credential>
Content-Type: application/json

{
  "amount": 150,
  "reason": "market.sale",
  "idempotencyKey": "12345678-1234-4234-8234-123456789abc:sale:17:stable-buy-token"
}
```

Success uses the same mutation receipt shape:

```json
{
  "balance": 1150,
  "transactionId": "stable-seller-credit-transaction",
  "idempotencyKey": "12345678-1234-4234-8234-123456789abc:sale:17:stable-buy-token"
}
```

Validate the authenticated game-server scope and seller ownership/binding.
Amount is a positive integer wallet-unit value, maximum 1,000,000,000. Reason is
`market.sale`; the underlying bridge accepts at most 128 ASCII ledger characters.
Keys are at most 160 ASCII identifier characters. Atomically add the amount and
persist a unique result by server/character/key; exact replay returns the original
receipt, changed amount/reason returns 409. Offline sellers must be supported;
existing receipts must reconcile after disconnect or life changes. No engine
item reference is required. This is a server credential capability, not a public
client-controlled credit endpoint.

The engine records the obligation only after the buyer's debit/delivery is
confirmed. No response, malformed receipt, unavailable endpoint or HTTP error
clears that obligation. Admission failures back off five seconds; other failures
retry the same payload/key after sixty seconds. A 404 therefore stays pending
until the endpoint is installed. Operators can inspect the pending `credits`
records; the player UI never claims that a seller payout has completed early.
Backend conflicts/auth failures require administrator correction rather than
discarding an owed amount. Payment and delivery are a durable saga, not a single
distributed database transaction.

## Ported presentation assets

The sixteen Sparks portrait frames and Static/Squelch/Hangup sounds were copied
from the installed RadioTraders Workshop 3807707103 and namespaced as ApocWallet
assets. The portrait uses its original eight-frame-per-second animation while
the operator speaks, a still frame while listening and bounded scan-line effects
while tuning. This ports RadioTraders' animated 2D portrait path; optional live
3D survivor/custom-outfit portrait infrastructure is not required. Source paths
and attribution are in the [asset provenance](../../ApocalipseBR-Wallet/common/media/textures/ApocWallet/operator/PROVENANCE.md).

## Verification

Run from the ExtractionMapUtils repository root:

```powershell
npm exec --yes --package=fengari-node-cli -- fengari tests/wallet-market.lua
npm exec --yes --package=fengari-node-cli -- fengari tests/wallet-market-client.lua
py -3 tests/wallet-translations.py
```

- `... fengari tests/wallet-market.lua`: 107 checks passed using production services,
  mocked engine/HTTP boundary. Covers tune authentication, immediate exact-item
  posting, duplicate tokens, private custody, server prices, competing buyers,
  debit gating, seller credit, failed-debit stock release, self-purchase success,
  offline reservation recovery, exact-condition delivery, 7-day publication and repost
  deadlines, expiry boundaries, private expired views, stale purchases, repost
  replay, search before pagination, exact-item returns, return restart recovery,
  post-expiry settlement and sale-fee rounding.
- `... fengari tests/wallet-market-client.lua`: 57 checks passed using production client,
  dialogue, portrait and panel code with native widget stubs. Covers handshake
  delay, local-player correlation, spoken codes/sectors, reply-only acknowledgments,
  page chatter limits, same-token retries, silent status checks, one ETA per job,
  quantity controls, six buttons, frame caching, measurement-free rendering,
  menu actions, filtered pagination, recovery/repost commands and stable retries.
- `py -3 tests/wallet-translations.py` passed catalog, fallback, placeholder,
  skin, key and UTF-8 checks. Tests use mocked engine and backend boundaries.
- Java: 105 production API/Kahlua/loopback HTTP checks passed; exact-JAR BuildOnly
  passed with 371 sources / 1062 classes, artifact directory
  `42.22.2/artifacts/market-radio-2026-11-11` in the Java patches repository.

Pending in-game verification: access to switched-off inventory, world and vehicle radios,
native speech bubbles, modal focus, portrait and sound appearance, item removal
replication, unloaded offline delivery, and the real debit/seller-credit backend.
No deployment was performed.

Expiry/search validation run (2026-11-12): market service 70 checks and market
client/UI 34 checks passed. Regression harnesses `wallet.lua` (96),
`wallet-courier.lua` (28), `wallet-courier-client.lua` (10),
`wallet-entity-store.lua` (21), `wallet-radio-ui.lua` (67), and
`wallet-radio-access.lua` passed via
`npm exec --yes --package=fengari-node-cli -- fengari tests/<name>.lua`.
`py -3 tests/wallet-translations.py` and `git diff --check` passed. The expected
mock persistence-failure log lines in the market harness exercise save failures.
New EN/PTBR catalog entries parsed successfully and all files touched by this
feature were checked for UTF-8 encoding without BOM. Tests mock engine/API
boundaries; in-game context-menu focus/layout, courier return replication, and
real backend net payouts remain unverified. No deployment was performed.

Immersion update verification (2026-11-12):
`npm exec --yes --package=fengari-node-cli -- fengari tests/wallet-market-client.lua`
passes transcript retention beyond 12 messages, wrapping, automatic following,
manual scroll preservation, layout rebuilding and the existing market-client
request/retry/portrait checks. Native scrolling, handheld/ham readability and
rendering beneath the user's radio overlay await in-game validation.
