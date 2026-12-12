# MeshHub decisions and open proposals

## M0 implementation choices

- Use Flutter 3.50.1 / Dart 3.14.0, a Linux-only generated runner under `apps/meshhub_flutter`, and a separate `packages/meshhub_domain` package. Other platform runners are deferred to M7, not declared supported now.
- Keep protocol-neutral models and `RadioAdapter` / `RadioTransport` / `MessageRepository` ports in the domain package. Testing-only mock adapters, fake byte transport and an in-memory repository live behind a separate `testing.dart` import. MeshCore and Meshtastic fixture identities/capabilities remain distinct; `ConversationTarget` prevents wrong-protocol sends and no cross-protocol bridging exists.
- Use `material_ui` 1.11.1 for the Flutter 3.50 template rather than its deprecated `flutter/material.dart` import. Themes are light/dark/tactical token variants, not final design approval.
- Suppress Flutter/Dart CLI analytics during development commands. No app telemetry is implemented.

## Owner-approved M0 exceptions and future decisions

- **Repository visibility:** The owner explicitly approved keeping MeshHUB **public for now** and authorized pushing `feature/issue-1-handoff` and opening a PR against `main` referencing Issue #1. This supersedes the handoff's private-repository M0 deliverable. Do not merge automatically. Avoid publishing secrets or personal message data.
- **Persistence:** The owner approved the in-memory fixture repository for M0 and deferred encrypted on-disk persistence. **Encryption is mandatory before storing real message history.** `MessageRepository` is a domain port; the fixture is separate in `testing.dart`. An encrypted store should implement the port and be injected at the app composition boundary without rewriting the existing messaging models or adapters. The current UI still uses static demo samples, not the repository: wire it to the port before real history. Design and test encrypted SQLite/key custody before claiming the M3 history gate complete.
- **M1 gate:** Begin real Heltec V3 / MeshCore 1.18.0 Bluetooth work only after the M0 PR is reviewed and merged. Prioritize discovery, pairing/authentication, connection, real device metadata, receive, test send, and automatic reconnection. Simulated results are not hardware proof; stop at M1 acceptance review.
- Choose a maintained BLE bridge only after device-level pairing/GATT/notification evidence. Linux `bluez` D-Bus is a feasible candidate, not an adopted production adapter.


## Encrypted history preview

- Owner explicitly requested encrypted message history, authorizing this persistence milestone. Real message persistence now goes through the domain `MessageHistoryRepository` / `MessageRepository` ports. The desktop composition root injects an AES-256-GCM repository and a Linux Secret Service key store; read-only radio CLI probes and tests do not implicitly persist real data.
- This increment uses a bounded authenticated encrypted snapshot (10,000 records / 16 MiB), not SQLCipher. The proposed SQLite/indexed-history architecture remains future work. The snapshot avoids unencrypted SQL journals/indexes and native database packaging while delivering verified encrypted restart recovery. No claim of completing all M3 search/contact/backup requirements is made.
- The encryption key is generated randomly and kept in the persistent default OS keyring, never beside ciphertext. Missing/locked keys, failed authentication, unsupported files and writer contention fail closed without plaintext fallback or destructive reset. The keyring's security and the OS session remain trust boundaries; application PIN locking and key backup/recovery are separate scope.
- History is a read-only archive separate from the live channel composer. Source radio/protocol/channel-key fingerprints stay in encrypted records; a historical channel slot never becomes a live send target. Local acceptance continues to mean peer delivery unverified. Simulated messages and drafts are excluded; saving/retrying storage never transmits RF.

## MeshCore send investigation — 2026-11-27

- Owner authorized investigating the reported inline-composer regression and strengthening composer-to-history testing. Keep RF hardware acceptance separate from synthetic path coverage; no radio operation is needed for this code investigation.
- Preserve the existing channel encoder: historical and pinned upstream 1.18.0 comparisons found no demonstrated layout regression. Fix only the independently reproduced completion-handler draft loss. Do not claim this fixes the reported peer nonreceipt.
- Add combined widget/session/encryption/reopen coverage with a fake BLE boundary rather than overriding `sendChannel`. Existing unit/UI tests remain, but do not independently prove the combined path or recipient delivery. See `docs/MESHCORE-SEND-INVESTIGATION.md`.

## 2026-11-28 — Incremental worldwide raster map preview

Owner explicitly requested the Map section and a topo option, with deployment anywhere in mind. Implement a renderer/provider boundary using pure Flutter raster tiles, OpenStreetMap and OpenTopoMap interactive defaults, runtime custom XYZ sources, and read-only licensed raster MBTiles for offline operation. No account, paid service, public-server region downloader or background map fetch is introduced. Contact coordinates are now retained in the selected connection's memory and labeled as unverified reports. Online tiles require explicit activation because requests reveal viewed areas. Provider terms require an operated/contracted backend before broad rollout. This requested map slice does not complete M6 terrain/RF modeling or advance/approve M1 hardware acceptance.


## 2026-12-01 — Owner-requested Mesh Glass and dashboard increment

The owner authorized the first recommended UI build: add Mesh Glass while keeping
all existing themes, add a radio dashboard, enrich node details and use desktop
space for list/detail presentation. Keep this as a presentation increment over
existing session evidence, not an expansion of radio commands or a claim of M1/M6
acceptance. Messages remains the landing screen and Firesky the launch default.
Use original procedural artwork; appearance choices remain session-only. Do not
fabricate battery/signal/route/GPS data. Retain protocol and encryption boundaries.
Personal photos, adjustable blur, new telemetry and RF probes are deferred.

## 2026-12-02 — Owner-requested repeater management preview

The owner requested provisions to work on a repeater through the app. Implement
remote MeshCore repeater login, settings queries and explicitly reviewed CLI
commands through the existing companion session. Keep direct serial access,
Meshtastic administration, backup/rollback and firmware work separate. Require
stored repeater identity, unambiguous key prefix and remote administrator proof;
never infer reachability or successful application from local acceptance. Route
administrative frames outside chat/history and do not persist credentials. Use
existing command serialization, correlate CLI reply prefixes, stop on uncertain
outcomes and retain all hardware acceptance gates. See docs/REPEATER-MANAGEMENT.md.

## 2026-12-02 — Owner-requested Wi-Fi laptop links

The owner requested Wi-Fi as an alternative laptop-to-MeshCore connection and
asked whether Meshtastic supports it. Both expose TCP on compatible hardware and
firmware. Add explicit manual host/port connections for both, retaining protocol
and encryption boundaries. MeshCore uses a small transport interface shared by
BLE/TCP; Meshtastic reuses its configuration-read-only link contract. This is an
additive interface change, not an overhaul of adapters or a claim of Meshtastic
messaging support. Preserve existing reconnect/no-replay behavior. Do not enable
Wi-Fi, change credentials, scan LANs, flash nodes or silently switch transports.
Expose TCP's trusted-LAN boundary and firmware requirements. Physical acceptance
remains pending; see docs/WIFI-CONNECTIONS.md.


## 2026-12-02 — Compact default presentation

Owner requested smaller UI sections. Tighten padding/artwork/large headings and
use desktop space at the existing 1000×700 launch size. Keep body typography,
platform text scaling and all themes; do not scale the whole app or alter the
window default. Existing session and radio behavior remains unchanged.
