# Extraction module documentation

The core mod controls the ApocalipseBR test-server lobby and will grow into the
orchestrator for extraction and other gameplay events. The server is intended to
be linked to PostgreSQL; the existing core Lua files do not implement that
integration. Repository conventions live in [AGENTS.md](../AGENTS.md).

## Features

- [ApocBR quest packs](features/apocbr-quest-packs.md) covers shared Lua registration, Discovery categories, and the Workshop quests with Carlos.

- [Courier recovery startup hotfix](hotfixes/wallet-courier-recovery-kahlua.md): fixes the unavailable `next()` call that blocked market persistence after polling removal.

- [Wallet entity persistence](features/wallet-entity-persistence.md): pack dependency, scoped game_runtime.mod_data mapping, atomic market projections and asynchronous trade checkpoints.
- [Wallet 0.1.1 order reset](features/wallet-0.1.1-order-reset.md) covers the one-time market cutover and shared-server rollout.

- [Wallet native-save hotfix](hotfixes/wallet-native-moddata-save.md): fixes the unexposed Lua save call, interrupted-post recovery and misleading unavailable-cargo responses.

- [Player market and radio operator](features/wallet-player-market.md): tune-in, PTBR coded speech, operator portrait/audio, player listings, exact-item delivery and seller-credit contract.

- [Cross-server player market](features/wallet-cross-server-market.md): portable custody, destination validation and the remaining shared PostgreSQL workflow.

- [Market operators and server gossip](features/wallet-market-operators.md): SPARKS/IRON ECHO, slow portrait snapshots, retained ten-minute contacts, server rule registration, coded bulletins and database-loaded PTBR response pools.

- [Wallet courier pickup and delivery](features/wallet-courier-delivery.md): location-scoped drone push events, batched immediate inventory pickup, persistent offline delivery and the proposed backend debit contract.

- [Wallet-owned skinned radio UI](features/wallet-radio-ui.md): independent handheld/ham windows, 34 skins, native walk-to-radio access, empty list and callback-driven balance display.

- [Wallet API connectivity](features/wallet-api-connectivity.md): independent wallet mod, four client/server layers, operation callbacks, explicit display refreshes and idle tick removal.

- [Persisted managed generators](features/persisted-fixed-power.md): startup entity query and native generator registration from PostgreSQL.

- [Lobby managed generator](features/lobby-fixed-power.md): optional startup registration of a native lobby generator.

Durable gameplay specifications and current behavior belong in `features/`.

- [NPC zombie kill quests](features/npc-kill-quests.md): dialogue actions, kill attribution, and credit delivery.
- [NPC actions and safehouse travel](features/npc-dialogue-actions.md): named server
  Lua handlers, pooled NPC responses and confirmed-arrival six-hour cooldown.

- [Initial lobby zombie cleanup](features/lobby-zombie-cleanup.md): opt-in cleanup
  forced streaming on every server startup, progress logs and loading-request release.

- [Independent respawn relocation](features/lobby-respawn-relocation.md):
  separate default-off death-respawn policy from login/server-transfer placement.
- [Successful-login history](features/successful-login-history.md): independent
  connection auditing and cached previous-server decisions for lobby relocation.

- [NPC dialogue](features/npc-dialogue.md): per-NPC right-click options, timed-action
  walk-up, server-owned reactions, cached roster subscriptions/push updates and
  dialogue registration hooks.
- [Database dialogue graphs and Lua login](features/npc-dialogue-graphs.md):
  startup content caching, ExtractionMapUtils-owned login requests, server-resolved PTBR dialogue,
  secret choices, account facts and bounded multipart transport.

- [Lobby sandbox configuration](features/lobby-sandbox-configuration.md): configurable
  perimeter bounds, 0..6 usable doors, zero-door closed-lobby login relocation
  and individual building restrictions.
- [Sandbox feature switches](features/sandbox-feature-switches.md): map reveal
  and lobby protection are on by default; relocation and money drops require opt-in.
- [Lobby placement and map visibility](features/lobby-and-map-visibility.md):
  existing foundation, configuration, and validation limits.
- [Lobby perimeter and RCON release](features/lobby-perimeter.md): bounded server
  construction, non-climbable military fences, and the command to remove exits.
- [Lobby construction protection](features/lobby-construction-protection.md):
  blocks player construction and upgrades, including overlapping B42 entities.
- [PostgreSQL event activation](features/postgresql-event-control.md): backend
  contract, guide schedule announcements and scheduled whole-perimeter removal.
- [Event definition schema](features/event-definition-schema.md): versioned regions,
  objectives and entity data, JSON validation and server Lua metadata intake.
- [Event runtime scaffold](features/event-runtime-scaffold.md): ordered preview
  modules, region lookup and release-confirmed console activation diagnostics.
- [Authoritative objectives and tracker](features/objective-tracker.md): scoped
  server progress, targeted versioned snapshots/updates and a cached client HUD.
- [Zombie money drops](features/zombie-money-drops.md): server-confirmed player
  kills add 1–10 money items to the corpse inventory.

Future event activation and database integration should receive their own feature
documents when designed. Mark proposals as planned until implemented.

## Hotfixes

- [Boat parking stalls](hotfixes/boat-parking-stall-registration.md) fixes the world-load error after the Tsar library removed its zone loader.

- [Carlos quest offer recovery](hotfixes/carlos-repeatable-quest-offer.md) keeps the Engine Parts dialogue available for rediscovery.

- [Wallet exact-item fulfillment](hotfixes/wallet-exact-item-fulfillment.md) requires a native snapshot for market purchases and recoveries.

- [Wallet modded item names](hotfixes/wallet-modded-item-names.md) uses installed display names for raw item IDs in the radio lists.

- [Wallet transcript word wrapping](hotfixes/wallet-transcript-word-wrap.md) keeps words and cargo references together when they fit on a line.

- [Wallet expired-list refresh after repost](hotfixes/wallet-repost-expired-refresh.md): pace automatic refreshes and retain them across server admission backpressure.

- [Wallet context menus at the cursor](hotfixes/wallet-context-menu-cursor.md): radio Menu and expired-stock actions open at the current cursor.

- [Wallet record mutations](hotfixes/wallet-record-mutations.md): targeted atomic persistence and zero SQL writes for unchanged payment admission retries.

- [Unsold wallet listing expiry](hotfixes/wallet-unsold-listing-expiry.md): initialize absent collections after database reload so never-purchased stock reaches the expired view and recovery flow.

- [Wallet loading, dispatch and diagnostics](hotfixes/wallet-loading-diagnostics.md): immediate per-player API admission, manual pending-intent retry and bounded client/server stage logs.

- [Managed generator validation and pre-warm](hotfixes/managed-generator-validation-and-prewarm.md): exact coordinate rejection logs and explicit bounded map pre-warming before placement.

- [Safehouse travel diagnostics](hotfixes/safehouse-travel-silent-cancellation.md):
  expose departure stages, native rejection and silent callback/polling failures.

- [Startup cleanup virtual population](hotfixes/lobby-cleanup-virtual-population.md):
  activate population on empty servers and verify delayed zombies before completion.

- [Out-of-map login recovery removal](hotfixes/disable-out-of-map-login-rescue.md):
  preserve out-of-map positions; retain water rescue and explicit lobby policies.

Targeted corrections and compatibility workarounds belong in `hotfixes/`.

- [Lobby layout configuration reset](hotfixes/lobby-layout-config-reset.md):
  reset saved state when the layout changes and leave old fences for admin cleanup.

- [Lobby fence between operations](hotfixes/lobby-fence-between-operations.md):
  rebuild the saved released perimeter when no operation is active, including
  while the next operation is queued.

- [NPC dialogue after respawn](hotfixes/npc-dialogue-respawn-roster.md): refresh
  stable-key/native-ID bindings, close old sessions and recover incomplete rosters.

- [Login options before online readiness](hotfixes/login-options-before-online-readiness.md):
  retain pending login checks until connection readiness and trace each relocation stage.

- [Boat radial seat boarding](hotfixes/boat-radial-seat-boarding.md): board an
  exterior seat immediately using radial-menu reach, preserving cabin access rules.

- [Boat cheat menu removal](hotfixes/boat-cheat-menu-removal.md): remove boat
  mechanics cheats, their callbacks, and debug boat spawning in both mod copies.

- [Invalid login position rescue](hotfixes/invalid-login-position-rescue.md): reset
  out-of-map and open-water logins during operations while preserving safe reconnects.

- [Closed-lobby login relocation](hotfixes/closed-lobby-login-relocation.md):
  preserve saved positions after manual release or scheduled operation activation.

- [English and Brazilian Portuguese labels](hotfixes/english-and-brazilian-portuguese-labels.md):
  correct English fallback text and add complete PTBR UI and sandbox translations.

- [NPC dialogue discovery payload](hotfixes/npc-dialogue-empty-discovery-payload.md):
  accept native payload-free roster requests instead of silently dropping them.

- [Chernarus road rendering](hotfixes/chernarus-road-rendering.md): existing
  cartography workaround and remaining in-game verification.
- [Lobby fence collision and exit removal](hotfixes/lobby-fence-collision-and-release.md):
  fixes the climbable perimeter/passable doors and migrates the existing save.
- [Lobby disassembly protection](hotfixes/lobby-disassembly-protection.md): blocks
  welding scrap, dismantling, furniture/floor pickup, sledgehammer destruction
  and ground-material shoveling throughout lobby squares on client and server.
- [Lobby construction startup](hotfixes/lobby-construction-load-order.md): loads
  building guards after B42 registers the server Lua dependencies.

## Reports

- [2026-11-14: Missing expired wallet listings](reports/2026-11-14-wallet-expired-listings-investigation.md): sparse SQL reload failure, character ownership, search filtering and retained-cargo inspection.

- [2026-11-12: Wallet PostgreSQL CPU review](reports/2026-11-12-wallet-postgres-cpu-review.md): full-state projection costs, background retries and read-only production capture.

- [2026-11-11: Wallet radio UI asset copy receipt](reports/2026-11-11-wallet-radio-ui-assets.json): source paths, dimensions and SHA-256 hashes for the 34 forked PNGs.

- [2026-11-11: Wallet radio UI fork map](reports/2026-11-11-wallet-radio-ui-fork-map.md): RadioTraders visual components, minimal artwork, dependency removal and callback wiring for an empty-list wallet window.

[Reports](reports/README.md) hold dated investigations and test results. They are
evidence for feature and hotfix documents, not the source of ongoing behavior
specifications.
