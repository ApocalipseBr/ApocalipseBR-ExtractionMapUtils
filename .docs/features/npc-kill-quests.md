# NPC zombie kill quests

ExtractionMapUtils registers the trusted NPC dialogue actions `quest.accept`,
`quest.status` and `quest.turn_in`. Only the engine's pending server
dialogue action and its authenticated visitor can admit requests. The server
forwards native zombie creation/death events to the agent and delivers a
focused quest status message to the correct local player slot. The client
uses the mod's EN and PTBR in-game UI translations.

When the agent returns a durable pending payout, the server mod submits the
existing wallet credit endpoint with the run UUID as its idempotency key. A
successful callback must match the request and payout key before the Lua
bridge confirms the receipt. Rejections and unknown outcomes stay pending
for engine retry.

This feature uses the agent's opt-in `apocbr.npc.quests.enabled` setting and
the manager's V67 migration and NPC authoring instructions. Its state is
independent of the event objective tracker.

Run `npm exec --offline --yes --package=fengari-node-cli -- fengari tests/kill-quest-bridge.lua`
for the dialogue, native event forwarding, private progress and receipt
adapter fixture. A dedicated server/client run is required to verify live
NPC dialogue and native attribution at the checkpoint.
