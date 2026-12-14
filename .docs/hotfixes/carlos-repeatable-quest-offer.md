# Carlos quest offer recovery

Carlos's Engine Parts offer previously used a PostgreSQL dialogue flag to
hide the choice after the first successful interaction. TheMission saves
discovery separately in world history. When the dialogue flag survived and
discovery was missing, the player had no way to ask Carlos again. The catalog
editor saves quest definitions separately from discovery history. The cause of
the reported loss of discovery remains unverified.

The manager's game-runtime V73 migration publishes a Carlos dialogue revision
without the offer's legacy gate and flag award. Existing flags can stay in
the database because this choice no longer reads them. The server-side
`themission.unlock.apocbrquests_engine_parts` action keeps using TheMission's API.
A repeat call succeeds and sends current discovery state without a toast.
If the server has lost the discovery entry, selecting the offer records it
again. Acceptance, completion and rewards belong to TheMission's normal flow.

Deploy the updated Lua and apply game-runtime V73, then restart the game
server to load the revised dialogue. Live gameplay validation is pending.

The dialogue graph, discovery toast, and quest pack harnesses passed 45, 25,
and 72 checks respectively. Run each with
`npm exec --yes --package=fengari-node-cli -- fengari tests/<harness>.lua`
using `human-dialogue-graphs`, `themission-discovery-toast`, and
`apocbr-quests`. The tests cover recovery with an old dialogue flag,
silent resync, and the existing quest reward claim path.

In disposable PostgreSQL 17, the game-runtime migrations published Carlos
revision 3 with both flags absent and the existing action binding intact.
The engine-role query also confirmed revision 2 still carries its old flags.
The manager's `NpcRaccoonCitySurvivorsMigrationTest` also passed all six
checks against that isolated PostgreSQL instance.
