# Revive buttons and rewarded ads

Target: 엄정, universe 10775366885, place 79514288026971. Based on Git a020d934 and Studio's loaded published version 51; active game script checksums matched before changes.

Death UI now has Return to Lobby, Buy revive token (or Use revive token when owned), and Watch ad to revive. V and the duplicate mobile revive control are removed. The existing developer product 3739499349 (29 Robux) supplies both paid and rewarded-ad revives. No other shop item starts an ad.

The client queries ad availability on the death offer. The server validates the active round, death, offer expiry, per-run limit, and busy state before opening a purchase or ad. An ad can be attempted once per death; the wait is bounded to 120 seconds. ShowAdResult is never used to grant rewards. ProcessReceipt grants the token through the existing receipt router. Duplicate/in-flight receipts cannot award twice. Late ad receipts retain a token rather than unexpectedly reviving someone in another round.

## Validation

- All 54 Luau files compile; Rojo build passes.
- Changed Luau files pass StyLua. Luau LSP with Roblox definitions reports no new type diagnostics compared with origin/main; existing unrelated diagnostics remain.
- `LUAU_BIN=/path/to/luau python3 tests/revive_regression.py`: 19 server regression assertions (expiry, duplicate requests/receipts, ad completion/cancellation/failure, per-run cap, late receipt, saved token, persistence failure/retry, alive player rejection, disconnected player retry).
- Studio test ad completed and revived the player: Status=Alive, Lives=1, ReviveTokens=0, ReviveUntil=0.
- Studio test purchase for 29 Robux completed with the same result; no actual charge. Persistence was mocked for local testing; Studio API access remained off.
- Mobile device simulator: TouchEnabled=true, viewport 801×413; both buttons visible and within viewport.
- Temporary test script removed. Final 70 Studio script sources match the Rojo build (rolling hash 7616050).
- Existing Studio warnings: disabled API access for stats/leaderboards, missing Trees model fallback, unrelated asset 203785492 type mismatch.

## Ad serving / rollout

Creator Hub rewarded-video serving enabled. Account/2FA/public game/monthly visitor requirements satisfied, but content questionnaire review was pending on 2026-12-09; review requested. Live ad inventory/eligibility cannot be certified by Studio's test ad. Until approved/available, users retain paid revive and lobby access.

Publish only to the target above. Do not shut down/restart existing servers. Existing servers keep their loaded code; newly started servers load the update. Rojo users must pull this commit before syncing or publishing.
