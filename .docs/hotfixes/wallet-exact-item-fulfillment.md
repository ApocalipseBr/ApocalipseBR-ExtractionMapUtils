# Wallet exact-item fulfillment

The [player market](../features/wallet-player-market.md) saves each original
item on the server before removing it from the seller. The Java codec calls
`InventoryItem.saveWithSize` and `InventoryItem.loadItem`. Build 42's item save
format records condition and current uses, and stores the attribute component
that contains item quality. It also stores native ammo and item mod data.
A mod must save any additional custom state for the courier to preserve it.

The courier also handles catalog goods created from an item type. A local
market record with a missing native snapshot could reach that catalog path.
Market purchases and expired-item recoveries now require a decodable snapshot
of the correct type for every unit before reserving or moving stock.
`PurchaseService.lua` guards pending and paid market orders that are reloaded,
and `CourierService.lua` marks exact cargo in new delivery jobs so that losing
the snapshot still leaves the job waiting for recovery. Catalog deliveries
continue to use their declared item type and quantity.

## Verification

Run `npm exec --yes --package=fengari-node-cli -- fengari tests/<name>.lua`
from the Wallet repository root.

- `wallet-market` passed 113 checks. Coverage includes a self-purchase at zero
  condition with nondefault quality and charges through a mocked codec,
  rejection of missing snapshots before reservation, and waiting for restored
  cargo instead of creating a fresh item.
- `wallet-courier` passed 52 checks, including pending and paid orders reloaded
  with missing data and ordinary catalog purchases.
- `wallet` passed 96 checks. The Java bridge repository's
  `mvn -q -o -Dtest=CourierItemCodecTest test` passed all five codec-envelope
  checks. Actual modded-item round trips on the dedicated server remain
  unverified.
