# Okey

Premium online Okey platform for Android and iOS.

## Product decisions

- Game modes: **Classic Okey** and **101 Okey**.
- Multiplayer: online, four seats per table.
- Visual direction: premium, realistic 3D table and tile presentation.
- Economy: virtual coins and player balances.
- Platforms: Android and iOS.
- Product name: Okey.
- Initial release scope: online multiplayer; offline/bot play is not included unless requested later.

## Technical direction

- Client: Flutter, sharing one codebase across Android and iOS.
- Identity and player profiles: Supabase Auth and Postgres.
- Matchmaking, room membership, turn validation, tile distribution, scoring and settlement must be validated by a trusted server. The mobile client must never be authoritative for game state or coin balances.
- Realtime transport: a dedicated authoritative game service with authenticated connections. Supabase Realtime may be used for non-critical presence or lobby updates, not as the sole authority for a live match.
- Secrets and privileged database credentials must never be shipped in the mobile app.

## Game modes

### Classic Okey

- 106 tiles: four colors, numbers 1–13, two copies of each, plus two false jokers.
- Four players; one indicator tile determines the joker.
- Each turn: draw one tile, then discard one tile.
- A valid finish is checked on the server according to Classic Okey rules.

### 101 Okey

- Four-player 101 ruleset, with its own deal, opening threshold, meld validation, turn flow, penalties and end-of-round scoring.
- Rule details (including table variants such as pair opening, penalties and hand limits) must be explicit server-side configuration rather than hidden client assumptions.
- Classic Okey and 101 Okey share tile primitives but have separate rule engines and scoring.

## Planned milestones

1. Repository and Flutter foundation; define shared tile/domain models and separate Classic/101 rule modules.
2. Implement and test deterministic tile generation, shuffling, indicator/joker selection and dealing.
3. Implement and test Classic Okey turn, meld/finish validation and scoring.
4. Implement and test 101 Okey opening, meld, turn, penalty and scoring rules.
5. Build the premium lobby, table, racks, tile interactions and animations.
6. Build authenticated matchmaking, private rooms, reconnect/resume and server-authoritative multiplayer.
7. Add virtual coin ledger, table entry/exit flows, rewards and anti-abuse controls.
8. Add profiles, friends, chat, rankings and moderation.
9. Run rule, concurrency, security, device and network-interruption tests; prepare Android and iOS releases.

## Non-negotiable integrity requirements

- Server is authoritative for randomization, tile ownership, turn order, legal moves, wins, scoring and coin changes.
- Use a cryptographically secure server-side random source for shuffling.
- Coin changes are ledger-backed and atomic; clients cannot set balances.
- Reconnects must restore the server's current match state without duplicating draws, discards or payouts.
- Do not implement real-money wagering, cash-out or transfers as part of the virtual coin system.

## Current status

- Repository verified: `Gazinizx/Okey`, default branch `main`.
- Product scope and technical direction recorded.
- Flutter project manifest, analysis configuration, premium lobby starter screen and widget test added.
- Shared domain layer now creates the 106 physical tiles and derives the joker from a valid indicator, including 13-to-1 wraparound and false-joker distinction; focused tests cover these invariants.
- Shared deterministic opening-deal logic now supports both modes: Classic deals 15 tiles to the dealer and 14 to each other seat; 101 deals 22 to the dealer and 21 to each other seat. The indicator, joker, hands and draw pile conserve all 106 unique tiles. The deal accepts a pre-shuffled server-provided sequence and performs no client-side randomization.
- Focused deal tests cover both modes, tile conservation, invalid/duplicate decks, invalid dealer seats, false-joker indicators and immutable results; these are included in the passing CI test suite.
- Classic Okey now has an immutable turn-state model: dealer begins with 15 and discards first; the next seat draws from the wall or latest discard, then discards and passes the turn. Invalid phase actions, foreign/forged tiles and attempts to use a 101 deal are rejected. After a discard, the remaining 14 tiles are checked for a valid finish, including seven pairs; a winner ends the round.
- Focused Classic turn tests cover dealer start, turn rotation, both draw sources, invalid actions, immutable snapshots and a complete seven-pairs win after discard. A forged tile reusing an owned tile ID is also rejected by exact tile equality.
- Classic hand-finish validation now checks whether all 14 tiles can be partitioned into valid runs and same-number groups. Physical joker tiles can fill missing positions; false jokers represent the indicator-derived joker tile. Focused tests cover valid/invalid hands, wildcards, false jokers, hand size and duplicate IDs.
- Added GitHub Actions workflow for `flutter pub get`, `flutter analyze --no-fatal-infos` and `flutter test` on pushes and pull requests. Earlier 101 engine, opening and table-extension checks passed; the latest Classic finish integration and tests are running through CI.
- 101 Okey has a separate opening validator for valid runs and same-number groups, explicit physical-joker face assignments, false-joker values, duplicate-tile protection and a configurable opening threshold (default 101). Pair-opening variants are not assumed.
- 101 Okey now has an immutable turn-state model for initial dealer discard, draw from wall/discard pile, first opening, table meld placement/extension, hand tile removal and finish-by-discard. Turn tests cover opening threshold, tile ownership, winner detection and immutable snapshots.
- 101 round scoring has a configurable domain calculator: winner penalty, unopened-player multiplier and special-finish multiplier are policy settings rather than hard-coded table rules. It calculates penalties from each player's remaining hand and the indicator-derived false-joker value. The 101 round state now invokes this calculator automatically when a player wins by discarding their final tile and exposes the immutable score result. Focused tests cover scoring policies and verify that round completion produces four-player scores. This remains local domain logic; trusted server settlement and persistent score/coin ledgers are not yet implemented.
- 101 later-turn layoff/extension rule variants, pair-opening variants, full configurable table-rule selection, online matchmaking, authentication and coin transactions remain unimplemented.
- Android/iOS release builds and device-level multiplayer tests are still outstanding.


## Legacy Android Okey reference

- The original [OnlineOkeyAndroid](https://github.com/irmakcan/OnlineOkeyAndroid) source is pinned as a Git submodule at `legacy/OnlineOkeyAndroid` for reference and attribution.
- Its original Java/AndEngine application is a separate legacy Android client; it is **not** compiled into this Flutter app. Its board, tile-back, tile-face and false-joker artwork is reused by the Flutter practice table.
- The upstream project is licensed under WTFPL; its license remains in the submodule's `COPYING` file.
