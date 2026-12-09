# Wallet modded item names

The market radio showed raw names from the server for some modded items,
including `LabItems.CmpSyringeWithCure`, although the client had a localized
name for the item.

`UI/MarketItemPreview.lua` resolves the exact full type through Build 42's
`ScriptManager:FindItem` and reads the loaded definition with
`Item:getDisplayName()`. It caches that name with the item texture.
`UI/MarketPanel.lua` uses the result in the market, backpack, expired stock
and preview heading. Raw IDs are replaced while existing descriptive names
and status tags stay intact. When the definition or its display name is
missing, the client uses a spaced version of the short identifier. The
server name and type are kept for search and transactions.

## Verification

From the repository root, `npm exec --yes --package=fengari-node-cli -- fengari
tests/wallet-market-client.lua` passed 106 checks including translated names,
missing definitions, item status, all three views and the preview heading.
The market service harness passed 110 checks. The translation validator and
`git diff --check` passed. The installed PTBR item catalog contains
`Cura Experimental` for the syringe. Native rendering in game still needs
verification.
