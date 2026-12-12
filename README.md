# MeshHUB

Development repository for a unified **Meshtastic + MeshCore** messaging, radio management, and mapping application. The owner explicitly approved keeping this repository **public for now** for M0 development and its pull request. Never commit secrets, personal message history, or radio credentials.

## Product goals
- Cross-platform Flutter application: Omarchy Linux first; eventually iOS, Android, macOS, and Windows.
- Unified inbox with Meshtastic/MeshCore filters, locally stored message history, and per-protocol encryption/identity boundaries.
- Multiple connected radios per network with smart Bluetooth/Wi-Fi reconnection, preferred sending radios and manual override.
- Advanced radio configuration, encrypted backups, guided onboarding, node diagnostics.
- Offline maps with terrain-aware coverage estimation and repeater planning.
- Five themes: Mesh Glass, Ember Camo, and Omarchy-inspired Firesky, Retro 82 and Bliss. See [theme references and behavior](docs/THEMES.md).
- Native installation packages with versioned manual updates.
- Public repository during development as explicitly approved by the owner for M0; revisit open-source licensing and release readiness before publishing software releases.

## Working approach
1. Read [AGENTS.md](AGENTS.md).
2. Copy the nine Markdown files from **MeshHub-Agent-Handoff.zip** into `docs/handoff/` (retain original filenames).
3. Follow `docs/handoff/00-START-HERE.md` and `docs/handoff/08-AGENT-FIRST-PROMPT.md`.
4. Build on branches with tests and milestone-based pull requests.
5. Require owner approval at each milestone checkpoint.

## First hardware milestone
On Omarchy Linux, connect via Bluetooth to **Heltec WiFi LoRa 32 V3 with MeshCore Companion firmware 1.18.0**; establish a working receive/send cycle and prove reliable reconnection.

Actual capabilities vary by firmware/transport and must be validated. Never silently bridge the two radio networks or bypass protocol-specific encryption and identity restrictions.

## Documents
See [docs/handoff](docs/handoff) for the nine imported source documents. The original ZIP is kept locally at the repository root but is not committed.

## Current implementation — M1 Field Test v0.1 checkpoint
- [Mesh Glass and radio workspace](docs/MESH-GLASS-DASHBOARD.md): optional contour/gradient/solid appearance, evidence-based radio dashboard, richer node details and adaptive desktop list/detail layout. All four existing themes remain available; no additional radio commands.
- [Linux Flutter app](apps/meshhub_flutter/README.md): the inbox shows live session messages, while the radio panel integrates a real MeshCore BLE/Companion session, session inbox, guarded send composer, encrypted history archive, diagnostics, and retry flow. [Field instructions](FIELD-TEST.md) describe release launch and physical acceptance tests.
- [Domain package](packages/meshhub_domain): protocol-separated models and adapter/transport/repository ports with a Companion v1.18.0 codec and synthetic fixture tests. Meshtastic has a separate BLE connection/configuration readback preview; live Meshtastic messaging remains unfinished.
- [BLE feasibility](docs/BLE-FEASIBILITY.md), [M1 hardware results](docs/M1-HARDWARE-RESULTS.md), [progress](PROGRESS.md), and [decisions](DECISIONS.md) separate real device evidence from unverified RF cases.
- M0 PR #2 was merged. The owner authorized consolidating the subsequent development branches into `main` on 2026-11-29. This source merge does not establish M1 hardware acceptance: current-build peer send/receive proof still requires a second endpoint and the RF delivery investigation remains open.
- MeshCore incoming and locally accepted outgoing messages can be saved in an AES-256-GCM archive with Linux keyring custody. The live feed remains a session view; archived messages are read separately. See [encrypted history](docs/ENCRYPTED-HISTORY.md).
- [Wi-Fi laptop connections](docs/WIFI-CONNECTIONS.md): manual host/port alternatives to Bluetooth for MeshCore (TCP 5000) and Meshtastic (TCP 4403). MeshCore retains its companion/repeater features; Meshtastic remains device-readback only. Physical Wi-Fi validation pending.
- [Repeater management](docs/REPEATER-MANAGEMENT.md): remote MeshCore administrator login, settings queries and reviewed commands through a connected companion. Synthetic tests only; physical repeater validation pending.
- [MeshCore node inventory](docs/MESHCORE-NODES.md): read local contacts, identify repeaters, search/filter and observe advertisement updates. Stored contacts do not prove current reachability; physical repeater acceptance is pending.
- [Map preview](docs/MAPS.md): worldwide OpenStreetMap streets/OpenTopoMap topo, radio-reported MeshCore position pins, custom raster sources and read-only offline raster MBTiles. Online tiles are opt-in; no public-server bulk downloads, terrain/RF estimates or live Meshtastic positions.
- The reported MeshCore inline-composer RF delivery regression remains unresolved. [Send investigation](docs/MESHCORE-SEND-INVESTIGATION.md) records source comparisons, the separately fixed late-response draft-loss defect, full composer-to-history tests and remaining physical acceptance steps.
