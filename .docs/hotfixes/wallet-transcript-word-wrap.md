# Wallet transcript word wrapping

The [radio transcript](../features/wallet-player-market.md) previously cut each
line at the last character that fit. This could split ordinary words and cargo
references in the middle.

`MarketPanel.lua` now measures complete words against the available line width.
Words move to the next line intact whenever they fit there. An individual token
wider than the entire strip breaks at UTF-8 character boundaries.

## Verification

Run from the repository root

```powershell
npm exec --yes --package=fengari-node-cli -- fengari tests/wallet-market-client.lua
git diff --check
```

The market client harness passed 76 checks, including complete words, accented
text and cargo codes in a narrow transcript. It also verified that oversized
tokens retain all their characters and that scrolling still works with mocked
widgets. Native radio font rendering remains unverified in game.
