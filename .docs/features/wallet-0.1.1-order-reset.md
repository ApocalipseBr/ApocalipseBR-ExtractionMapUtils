# Wallet 0.1.1 order reset

Wallet 0.1.1 retires the previous market cycle on the first upgraded startup.
Prior listings, purchase orders, return requests and unfinished courier work
become inactive. Expired listings from that cycle can no longer be recovered
or reposted. Newly posted stock follows the normal expiry and recovery rules.

The server retains prior orders, receipts and cargo records for reconciliation.
The reset issues no refunds, recalls no items already handed off and keeps
seller credits that were already recorded. The existing balance service and
ledger remain authoritative.

## Shared market rollout

1. Stop every Wallet writer connected to the shared game-runtime database.
2. Run [the shared listing cutover](../../tools/wallet-0.1.1-retire-shared-listings.sql)
   with a database role authorized to update the Wallet records. This retires
   listings from offline worlds too. V60's existing trigger removes them from
   the bulletin in the same transaction.
3. Install Wallet 0.1.1 on the servers and clients, then restart the servers.
   Each world independently freezes old orders before enabling its workers.

The Lua reset commits records in batches and saves its completion marker with
the final batch. Restarting during the reset resumes from the committed records.
Worlds without a shared catalog only need the mod update and restart.
Downgrading can reactivate old jobs and payment intents whose invalidation flag
older versions do not understand.

## Verification

Run `npm exec --yes --package=fengari-node-cli -- fengari tests/wallet-entity-store.lua`
from the repository root. The regression covers a partial reset and restart,
old paid orders and recovery receipts, retained cargo and seller payout
records, and new delivery jobs after the reset marker is committed. The
Wallet market, courier, market client, courier client and balance harnesses
also passed.

The shared listing SQL passed against isolated PostgreSQL with the V54 and V60
migrations. The test covered offline-world stock, catalog projection cleanup,
retained cargo and a second execution with no further changes. Dedicated-server
and client validation remains pending.
