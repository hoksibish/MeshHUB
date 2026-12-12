# MeshHub progress — Issue #1 / Milestone 0

## Scope and provenance

- Branch: `feature/issue-1-handoff`, created from `main` at `61d2902`. Handoff import `2f9abc0`, M0 implementation `dbe2a0c`, and owner-decision documentation `b6cd1d6` were pushed. PR **#2** is open against `main`, referencing Issue #1; do not merge automatically.
- `MeshHub-Agent-Handoff.zip` was copied to the repository root **before** extraction. `unzip -t` passed; all nine imported `docs/handoff/0*.md` files match the archive members byte-for-byte. The ZIP remains untracked locally, not part of the source commit.
- Read `AGENTS.md`, `README.md`, all nine handoff files, and GitHub Issue #1. Issue #1 requires an Omarchy Flutter sample, checks, environment/hardware report, and a PR; no real RF claim is allowed.

## Environment and setup

- Omarchy 4.5.0; kernel `7.2.15-1-omarchy`; x86_64 Intel Core i9-12900H; Git 2.56.0; user `jbarr` in `uucp` and `wheel` groups. Bluetooth service active, one powered controller, BlueZ 5.87; `/dev/rfkill` is root:rfkill mode 664. No radio pairing or Heltec firmware read was performed.
- Official Flutter Linux stable archive 3.50.1 / Dart 3.14.0 downloaded and checked against release SHA-256 `4ad17fc8462fbcef2ba19ff4a78c0a16b7147fde1add8578e267ea62cdb92678`. Installed in `~/.local/share/flutter-sdk`. CMake 4.4.5 and Ninja 1.13.2 installed under `~/.local/bin` with `uv tool install`; Clang, GTK 3, pkg-config were already available. All Flutter/Dart commands used `FLUTTER_SUPPRESS_ANALYTICS=true DART_SUPPRESS_ANALYTICS=true`.
- `flutter doctor -v`: Linux desktop toolchain ✓, Linux desktop device ✓; Android SDK and Chrome missing (not required for Linux M0); `eglinfo` unavailable warning.

## M0 implementation and actual checks

- `apps/meshhub_flutter`: Linux release sample with adaptive sidebar/bottom navigation, light/dark/tactical themes, a clearly labeled **SIMULATED** inbox with protocol filters, and an honest no-real-radio screen. Built release binary launched as a Wayland window (Hyprland listed the `meshhub_flutter` client); a screenshot could not be captured from this tool session.
- `packages/meshhub_domain`: protocol-distinct models, `RadioAdapter` / `RadioTransport` / `MessageRepository` ports, a protocol-guarded simulation-only mock radio with incoming stream, an in-memory fake byte transport, and synthetic sample store. No BLE connection, disk persistence or RF transmission implemented.
- `apps/meshhub_flutter/lib/diagnostics.dart`: fixed-code diagnostic logger; no identifiers or payload arguments accepted. The test verifies a redacted disconnect event. It is not yet wired to real radio events.
- `.github/workflows/ci.yml`: headless Linux format, analyze, unit/widget test, release build workflow; GitHub Actions checks are running on PR #2 (no passing remote result claimed yet).
- Local check command from repo root: `flutter pub get`, `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze`, `flutter test` in each package; `flutter build linux --release` in the app; `git diff --check`.
- Exact latest local results (rerun before commit): domain **9 tests passed**, app **2 widget/unit tests passed**, both analyzers **No issues found**, both format checks unchanged, Linux release **Built build/linux/x64/release/bundle/meshhub_flutter**, diff check passed. Test-first RED failures were observed before implementing the protocol-boundary, incoming-stream, fake-transport and close/reopen lifecycle, diagnostic-logger, repository and inbox behaviors.
- Linux BLE evidence: OS LE scan started and completed; no MeshCore UUID/name observed. A throwaway Dart `bluez` 0.9.0 probe connected to BlueZ D-Bus, counted one adapter and three known device records, and closed. No pairing, GATT subscription, or live Heltec connection; details in `docs/BLE-FEASIBILITY.md`.

## M0 acceptance checklist and gaps

- [x] Nine handoff files version-controlled on a feature branch and read before coding.
- [x] OS/CPU/toolchain/Bluetooth permissions/hardware prerequisites documented.
- [x] Protocol-separated interfaces and a mock Linux Flutter inbox sample built and tested.
- [x] BLE scan / D-Bus feasibility demonstrated without pairing or claimed RF messaging.
- [x] Local formatting, static analysis, tests and Linux release build pass.
- [x] Owner approved keeping the repository public for now, the in-memory M0 fixture, and the feature-branch push/PR. The handoff's private-repo and local-persistence M0 deliverables are explicitly waived/deferred for this gate.
- [ ] Encrypted on-disk persistence **not implemented**; no real message history may be stored until encryption is implemented and tested. The domain depends on the `MessageRepository` port rather than the in-memory implementation, allowing a future encrypted implementation to replace it without rewriting the domain. Demo UI still needs repository wiring before real history.
- [x] PR #2 opened against `main`, referencing Issue #1; merge remains manual. Remote GitHub Actions checks were in progress at submission and must be checked before review/merge.
- [ ] M0 PR review and merge required before starting M1. M1 real-hardware tests require the Heltec powered nearby and a second MeshCore endpoint/contact; stop at the M1 acceptance gate.

No real radio message was sent or received. No device settings, keys, channels or firmware were changed. No M1 work had begun **at this M0 snapshot**.

## M1 Field Test v0.1 checkpoint — 2026-11-24 UTC

- M0 PR #2 was subsequently merged. M1 is on `feature/m1-meshcore-ble`, not merged. See `docs/M1-HARDWARE-RESULTS.md` and `FIELD-TEST.md` for chronological, sanitized evidence and the procedure.
- The app now has explicit MeshCore BlueZ discovery/selection, authenticated GATT and Companion handshake, device-reported model/version/identity/RF readback, in-memory incoming-event pipeline and exact-frame dedupe, default live-only Inbox with labeled simulation toggle, guarded channel/direct send, count-only diagnostics, and bounded no-replay BLE reconnection. Meshtastic remains simulated and protocol-isolated. The radio queue is drained into volatile RAM only; no real history is persisted.
- A physical Heltec V3 reported `v1.18.0-81dbae5`, protocol 14 and 910.525 MHz / 62.5 kHz / SF7 / CR5 via the same session class used by the UI. One deliberate local BLE disconnect recovered with one retry and fresh firmware readback; the initial OS connection was restored. No RF send, peer receive, radio reboot, out-of-range, or BlueZ restart was claimed.
- Final local checks: domain **26 tests passed**, app **39 tests passed**, both format checks unchanged and analyzers clean, Linux release build passed. `run-field-test.sh --check` found the executable. The native Linux runner was subsequently rebuilt with a GTK header bar; the app suite and release build passed again. A live cropped Wayland capture confirmed the new 900×650 floating window's minimize/maximize/close controls and readable content. The older borderless process was left running behind it to preserve any volatile inbox data.
- Field Test v0.1 is a **readiness checkpoint, not M1 completion**. A second MeshCore endpoint plus operating-region/destination verification is required for RF send/receive evidence. No M1 merge without owner approval.

## M1 channel-feed field iteration — 2026-11-24 UTC

- Added read-only MeshCore `GET_CHANNEL` queries across all 40 device-reported slots. The codec discards returned 16-byte secrets; only named slot metadata is held in memory. The first strict parser incorrectly assumed bytes after a NUL-terminated name must be zero, while the physical Heltec returned nonzero tail bytes. A new synthetic regression test reproduces that case; parsing now stops at NUL without decoding the tail.
- A bounded read-only probe using the same `MeshCoreFieldSession` identified the previously authenticated Heltec V3 firmware `v1.18.0-81dbae5`, received all 40 channel responses and found **4 named channel slots**. The probe did not print names, keys, BLE IDs or payloads; it disabled receive queue drain and sent no RF. A live cropped view of the app subsequently showed four named channel cards from the connected radio; no secret or name was copied into this report. The owner has not yet confirmed sending from the new inline composer.
- Inbox now shows configured channel names/slots, lets a user open a session-only chronological feed and compose inside that channel. Explicit preset/region/peer verification still gates a single send; an outbound card appears only on local acceptance and says peer delivery is unverified. Direct-contact test send remains in Radios. True nested post replies and verified channel sender IDs are not supplied by Companion packets. No plaintext history is persisted.
- This iteration does **not** establish RF recipient delivery; the owner's report that a test appeared successful has not been reconciled with peer-side evidence. M1 remains on `feature/m1-meshcore-ble`, unmerged.
- Final checks after the physical readback parser fix and a screenshot-detected low-contrast heading regression: domain **29 tests passed**, app **50 tests passed**, both format checks unchanged, analyzers clean, `git diff --check` clean, and Linux release build succeeded. The previous running app was not restarted during the readback; one new release window later mapped on workspace 1 (floating, not fullscreen). A screenshot of the final contrast correction was blocked by the desktop capture timing out; widget-level color assertion passed. Do not infer peer delivery from these checks.

## M1 owner RF regression report — 2026-11-24

- Owner confirmed a channel message sent through the earlier pre-channel-UI field-test build was received by two network participants.
- After the channel-based UI change, the owner attempted another channel message **while still within repeater range**, but it did not reach the intended participants. Cause **unresolved**; do not attribute this attempt to being out of coverage. A successful local-radio acceptance, if observed, would not demonstrate RF delivery.
- Owner has since moved out of repeater range and cannot repeat the peer-confirmation test right now. **Do not mark the new inline channel composer end-to-end verified or approve/merge M1 on the strength of the older transmission.**
- A follow-up UI change adds connection/send status in the open channel feed, explicitly explaining that MeshHub does not establish repeater coverage or recipient delivery. This change does not modify the transmit path or resolve the regression.
- Pending next opportunity in range: compare pre-UI and inline channel send path; record exact channel slot, connected/Companion state, local send result and recipient confirmation without publishing any message content, secrets, identities or BLE identifiers. Inspect the receive path independently. No automatic replay of uncertain sends.


## Meshtastic BLE connection and pairing preview — 2026-11-24

- Owner authorized Meshtastic Bluetooth connection/pairing for the Heltec V3 now flashed with Meshtastic. Implemented locally on `feature/meshtastic-ble-pairing`, preserving the previous esptool detection fix. No merge or push performed.
- Added separate Meshtastic service discovery, selected-device BlueZ KeyboardOnly pairing agent, six-digit PIN entry inside MeshHub, read-only config nonce handshake, device identity/firmware/hardware readback and manual disconnect. Config completion and node identity are required before readiness. No MeshCore frames, RF messages, settings writes, automatic retries or plaintext persistence are added.
- Firmware Manager now blocks USB operations while either protocol is connecting or connected. Pairing cancellation/disposal closes the owned BLE resources; existing bonds are reused rather than silently deleted.
- Verified commands in `apps/meshhub_flutter`: `flutter pub get --offline`; Dart formatting; `flutter analyze --no-pub` (no issues); `flutter test --no-pub --reporter expanded` (**100 passed**); `flutter build linux --release --no-pub` (passed). Updated scrolling in existing UI tests to wait for layout before tapping controls, including the previously failing erase-option test.
- Hardware evidence: BlueZ sees the Meshtastic service on the flashed Heltec V3; it was unpaired and disconnected at inspection. On 2026-11-25 the owner reported **"Connected and shows firmware"** after following the new in-app discovery/pairing flow, confirming a physical Meshtastic connection and firmware readback. Reconnect, cancellation, wrong-PIN recovery and power-loss cases still need individual physical acceptance. No firmware, RF preset, channel key or radio setting changed during this implementation.
- Protocol references, limitations and physical acceptance steps: `docs/MESHTASTIC-BLE.md`. Meshtastic chat/settings remain outside this connection milestone.


## Four replacement themes — 2026-11-25

- Owner requested removal of all existing themes and four replacements inspired by the named Omarchy Themes references. Implemented locally on `feature/four-new-themes`, preserving the Meshtastic connection/pairing and esptool fixes. No merge or push performed.
- Removed Light, Dark, Tactical and `tactical_hud.dart`. Added central Firesky, Cyberpunk, Retro 82 and Bliss palettes, component styling, palette-menu labels/swatches and Settings choices. Firesky is the default. Retro 82 instrumentation now uses palette-driven square panels and link readouts; the retired fixed-color HUD/grid/reticle painters are removed.
- Referenced all four previews on omarchythemes.com. Styling includes distinct backgrounds, typography, radii, button shapes, forms and navigation. Sources/credits and session-only preference behavior: `docs/THEMES.md`. No upstream wallpapers or theme code bundled, and no desktop configuration changed.
- Verification: formatter clean, `flutter analyze --no-pub` clean, full app suite **103 passed**, and `flutter build linux --release --no-pub` passed. Added 4.5:1 contrast checks and theme switching/render checks at 1200×900 and 390×844; reviewed offline preview captures. Fixed a Material ancestor issue in the new instrument panel caught by the existing erase-option widget test.
- Radio/firmware command behavior was not changed by this appearance work. Physical radio acceptance evidence remains as previously recorded.


## Modern shared app layout — 2026-11-25

- Owner approved the four theme palettes and requested a more modern app. Implemented locally on `feature/modern-app-layout`, retaining all four palettes and the existing connection/firmware work. No merge or push performed.
- Added a floating rounded sidebar with persistent text labels at laptop widths, an updated brand header, a gradient welcome panel, primary connection/channel actions, three responsive session summaries and a calmer activity empty state. Phones use a floating rounded bottom navigation bar and compact side-by-side summaries. Centered large-window content and increased card/form radii across themes.
- Removed the separate console-style Retro 82 dashboard, uppercase headings and instrument sections from the app's primary screens. All four palettes share the modern layout and readable app typography. The brand artwork is decorative, not measured radio topology.
- Header connection status now observes both protocol sessions. Full-suite scrolling uncovered synchronous status notification during pairing-panel disposal; status refresh is scheduled after the frame and cancelling an absent PIN no longer emits an unnecessary change event.
- Verification: formatter and `git diff --check` clean; `flutter analyze --no-pub` clean; full app suite **103 passed**; existing contrast and four-theme switch/render checks pass at 1200×900 and 390×844. Reviewed offline preview renders. `flutter build linux --release --no-pub` passed. No RF send, settings change or physical radio acceptance test performed as part of this appearance update.


## MeshCore pairing inside MeshHub — 2026-11-25

- Owner requested pushing the current build first, then implementing in-app MeshCore pairing. Saved the Meshtastic/theme/modern-layout build as `88065f5`, pushed `feature/modern-app-layout`, and opened draft PR #5 against the existing UI branch. GitHub CI passed for that snapshot. Pairing work is isolated on `feature/meshcore-in-app-pairing`; nothing merged.
- Extracted the device-scoped BlueZ KeyboardOnly PIN handler into `ble_pairing.dart`, shared by MeshCore and Meshtastic while retaining separate transport/session/protocol implementations. Manual MeshCore Pair & connect waits for agent registration, requests the six-digit PIN in a masked MeshHub field, and then completes the existing GATT/Companion handshake. Valid existing OS bonds skip PIN entry. No default PIN, automatic confirmation, system-default agent, RF send, radio settings write or PIN persistence is introduced.
- Added Cancel pairing/connection, late-response guards, pairing cleanup/timeouts and busy gating through disconnection. The app explicitly opts into manual pairing. Read-only CLI probes remain paired-only, and automatic reconnect cannot initiate pairing or open a PIN prompt.
- Verification: formatter and analysis clean, full app suite **110 passed**. Tests cover fresh pairing before any Companion request, malformed/wrong synthetic PINs, cancellation and late PIN submission, manual recovery, existing bonds, automatic reconnect restrictions, read-only session restrictions and the masked PIN widget. Existing Meshtastic agent/session tests pass after extraction. `flutter build linux --release --no-pub` passed.
- Hardware evidence: the owner previously completed terminal-assisted MeshCore pairing after BlueZ reported no available PIN agent, and confirmed that fixed the connection. No existing bond was deleted to force a first-time test of this new app UI. First-time physical MeshCore PIN entry through MeshHub remains pending independent acceptance; software tests do not establish that hardware result.
- Updated `FIELD-TEST.md` and the app README to replace the old OS-pairing prerequisite with the new Pair & connect flow. Never put PINs in chat, logs, issues or message fields.


## Encrypted message history preview

- Owner requested encrypted persistence. Implemented on `feature/encrypted-message-history`, stacked on the in-app MeshCore pairing work. The new desktop composition opens an authenticated AES-256-GCM vault with a random key stored only in the persistent default Linux Secret Service keyring. No plaintext fallback, key export or automatic reset of unreadable history is introduced.
- Added a domain history repository port and source-scoped records; serialized writes, private permissions, process locking, encrypted temporary files and atomic replacement; tamper/wrong/missing-key rejection; explicit full/unavailable errors. Incoming MeshCore frames and locally accepted channel/direct sends are saved with original delivery semantics. Frame deduplication persists across restarts. Protocol, radio identity and channel-key fingerprints remain separate; raw channel keys and PINs are excluded.
- Added the History icon and Settings → Privacy archive action, offline search/protocol filters, read-only history cards, prominent unavailable-history notice and retry of unsaved records without RF replay. The live channel feed remains a session view. Earlier lost sessions cannot be recovered. Meshtastic live messaging remains unfinished.
- Verification: app analysis clean and **134 app tests passed**; domain formatter/analysis clean and **29 domain tests passed**. Added real-encryption at-rest scans, close/reopen recovery, nonce/authentication/key failure tests, concurrency/permissions/limits/locking/symlink cases, plus actual session/frame persistence, scope changes, uncertain-send exclusion, keyring recovery and archive navigation/search tests. A short-window sidebar overflow exposed by the warning test was corrected with scrollable navigation. `flutter build linux --release --no-pub` passed.
- Real laptop validation: persistent default keyring exists and was unlocked. `dart run tool/history_keyring_probe.dart` passed an AES-GCM synthetic save → close → OS-keyring readback → reopen round trip, printed no keys or message contents and removed only its temporary synthetic vault. The app's dedicated master key remains in the OS keyring for runtime use. This proves local storage integration, not live peer RF delivery.
- Threat model, sources, limits, licenses and recovery caveats: `docs/ENCRYPTED-HISTORY.md`; architectural exception recorded in `DECISIONS.md`. No app PIN, secure deletion, encrypted backup UI, key export, cloud sync or SQLCipher claim. No existing real history or radio bond was deleted for testing.

## MeshCore composer-to-history investigation — 2026-11-27

- Owner requested investigation of the reported send regression and stronger composer-to-history coverage. Implemented on `fix/meshcore-composer-history`, based on encrypted-history `bcdd2a5` (PR #7). No physical Bluetooth connection, RF transmission, firmware change or radio settings write was performed.
- Compared pre-channel `82eb7fb`, channel-feed `99af379` and current baseline; the channel encoder is unchanged. Pinned upstream Companion 1.18.0 confirms command/type/slot/little-endian timestamp/UTF-8 layout and local OK/error handling. Original peer-nonreceipt cause remains unknown; no encoder/routing change or M1 acceptance claim.
- Reproduced a separate real defect: delayed Trail acceptance erased a newly entered Public draft. The test failed before the fix. Completion now clears only the still-matching submitted draft; a newer same-channel edit is preserved too. Accepted history retains the original message and source slot.
- Added six widget integration tests with the actual composer → real field session → encoder → controlled BLE reply → real AES-GCM repository → close/reopen → archive. Assertions cover sparse slot 2 vs list position 1, multibyte text and timestamp, one send/disabled pending action, interleaved queue notification, local-only delivery evidence, ciphertext scan, rejection/timeout/drop, late ACK exclusion and no reconnect/storage replay. No `sendChannel` override is used.
- Verification in `apps/meshhub_flutter`: `dart format --output=none --set-exit-if-changed lib test` clean; `flutter analyze --no-pub` clean; `flutter test --no-pub --reporter expanded` **140 passed**; `flutter build linux --release --no-pub` passed; root `git diff --check` clean. Domain code unchanged; no new domain test claim. Targeted integration run **6 passed**. Initial build failed solely because generated CMake cache referenced the old `Meshtastic` workspace path; removed only generated `CMakeCache.txt` / `CMakeFiles` and rebuilt successfully under `meshhub`.
- Updated README and field checkpoint to reflect current pairing/history previews. Detailed findings and remaining peer-confirmed official-client comparison are in `docs/MESHCORE-SEND-INVESTIGATION.md`. Nothing merged; original RF regression remains open.

## Remove simulated examples from the app — 2026-11-28

- Owner requested removal of simulated test options. Implemented on `fix/remove-simulated-options`; no push or merge performed.
- Removed the Channels simulation switch, sample inbox loading, simulation banner and production import of domain testing helpers. Removed the obsolete sample-toggle widget test and updated app/field documentation. Synthetic protocol/test fixtures and encrypted-history rejection of simulated records remain available for automated verification.
- Verification in `apps/meshhub_flutter`: `dart format --output=none --set-exit-if-changed lib/main.dart test/app_test.dart` clean; `flutter analyze --no-pub` clean; `flutter test --no-pub --reporter compact` **139 passed**; `flutter build linux --release --no-pub` passed. Root `git diff --check` clean. No physical radio operations performed.
- Manual check after restarting: open Channels; confirm the simulated examples switch/banner and sample conversations are absent, and radio discovery/channel controls remain available. The running desktop session has been left open to preserve any drafts or unsaved messages.

## MeshCore node and repeater inventory — 2026-11-28

- Owner requested live node/repeater visibility and confirmed the nearby repeater is MeshCore. Implemented locally on `feature/meshcore-node-inventory`, preserving the requested removal of simulated examples. No push or merge performed.
- Replaced the Nodes placeholder with the selected companion's stored contacts, repeater roles, search, Repeaters only filtering, refresh, public identity details and distinctly labeled remote advertisement/local observation timestamps. New advertisements update the session view; deleted/full-store notifications are handled. Disconnect or switching radios clears all node metadata. Meshtastic inventory remains unsupported.
- Added a pinned Companion 1.18.0 contact parser and serialized local GET_CONTACTS streaming transaction. Full-list validation and bounded buffering prevent partial snapshots; timeouts require reconnect before another contact read to reject late records. Concurrent message/channel commands stay serialized. No RF probe, self-advertisement, login, telemetry request, contact write or radio setting change was introduced. GPS/path bytes are discarded; public names and keys remain in memory, with no node persistence/logging.
- Verification: `flutter analyze --no-pub` clean for app and domain; `dart format --output=none --set-exit-if-changed lib test` clean for app; `flutter test --no-pub --reporter expanded` **149 app tests passed** and **32 domain tests passed**. After final review, added a snapshot-race fix so live advertisements win over an in-flight read even when remote timestamps match or clocks move backward; all **11 focused node tests passed** after that fix. `flutter build linux --release --no-pub` passed, then was rerun successfully after the timing fix; `./run-field-test.sh --check` confirms the bundle executable. Coverage includes strict parsing, unknown roles, UTF-8/NUL names, incomplete/duplicate/oversized lists, queue serialization, timeout/late frames, disconnect clearing, deletion during reads, advertisement merging/coalescing and 1200px/390px search/filter/detail layouts. Root `git diff --check` clean.
- Protocol sources, limitations and manual acceptance are in `docs/MESHCORE-NODES.md`. The owner's actual repeater has not been observed by this implementation yet. Stored contacts and relayed advertisements do not prove a direct link, current coverage or recipient delivery. No physical Bluetooth or RF operation was performed for this change; M1 peer send/receive acceptance remains pending.

## Worldwide map, topo and offline raster preview — 2026-11-28

- Owner requested building the Map section with worldwide deployment in mind and a topographic option. Implemented locally on `feature/worldwide-map`, retaining the node inventory and simulation-removal work. Nothing pushed or merged; this does not complete M6 or approve M1 physical RF acceptance.
- Replaced the Map placeholder with `flutter_map` 8.3.2: OpenStreetMap Standard streets, OpenTopoMap topo, runtime custom HTTPS raster XYZ source, pan/zoom, readable map controls/scale, coordinate navigation, repeater filtering, fit-to-nodes and marker provenance/timestamps. Nodes → View on map focuses a reported position. Source/filter/viewport choices survive navigation within the running session.
- MeshCore contact GPS bytes are now parsed as signed microdegrees and retained only in connection memory. Missing/invalid/ambiguous (0,0) and out-of-projection positions are not fabricated or clamped into pins. Coordinates, radio names and keys are never sent as map-service payloads. Approximate viewed areas are necessarily visible to online tile providers; online loading is opt-in and ordinary built-in-source HTTP caching is disclosed. No location editing, host geolocation, geocoding, RF probe/transmission or radio setting write added.
- Added read-only raster MBTiles packages (PNG/JPEG/WebP) on a worker isolate using host SQLite via bindings 2.9.4. Metadata/format/bounds/zoom/attribution and tile byte/pixel limits are checked; TMS Y inversion is tested. File stays in place and unchanged. Missing tiles are explicit, with no network fallback. Offline close disables online loading. Vector packages and public-server bulk downloads are not implemented. Custom source URLs/tokens remain session-only; persistent custom-source HTTP caching is disabled.
- Service/license review: official OSM public tile policy and OpenTopoMap about/source pages; visible attribution and license links; identifiable User-Agent, HTTP-aware built-in-source caching and no pan/keep buffers or retina prefetch. HEAD checks of the two configured public tile endpoints returned HTTP 200/image PNG; no bulk map data fetched. Source terms, limits, production hosting guidance and physical checks are in `docs/MAPS.md`; README, field instructions, decision log, node docs and dependency/license review updated.
- Final verification: final `flutter build linux --release --no-pub` passed; launcher verification points to this checkout. App and domain `flutter analyze --no-pub` clean; app `dart format --output=none --set-exit-if-changed lib test` clean; `flutter test --no-pub --reporter expanded` **163 app tests passed**, and **33 domain tests passed**. New cases cover signed hemispheric/zero/polar positions, source URL validation, online opt-in, source lifetime/switching, marker provenance/disconnect, read-only package immutability and attribution, unsupported/malformed/oversized packages, actual raster rendering, TMS conversion, failed network-tile redaction/retry and offline removal. The offline renderer test caught and drove a fix for async image completion after layer/cache disposal; focused map/network tests **7 passed** after the fix. Root `git diff --check` clean.
- Rendered and visually inspected synthetic map previews at 1200px and 390px, including light background contrast; added opaque zoom-control/scale backgrounds. Layout tests also cover a short 760×350 window. Synthetic QA files are in `/tmp`, not repository assets or app simulation options. No real node locations were captured. Real repeater position accuracy, regional detail/availability and offline publisher-package quality remain for owner acceptance. Numerical terrain/DEM/Fresnel/RF coverage and Meshtastic positions are not implemented.


## 2026-11-29 — Owner-authorized GitHub synchronization

- Owner requested comparing local code with GitHub, pushing missing updates and merging them. GitHub `main` was 159 commits behind local HEAD, with six open stacked PRs (#3–#8); simulation removal, node inventory and maps were still uncommitted locally. Prepare one cumulative PR against `main` to preserve the complete development history. This is source integration approval, not physical milestone acceptance.
- Revalidated both packages: Dart formatting unchanged, Flutter analysis clean, **163 app tests** and **33 domain tests** passed; `flutter build linux --release --no-pub` passed. `git diff --check` clean. No radio transmission, pairing or configuration operation performed.
- Formatting required SDK-cache write access outside the read-only command sandbox. The sandboxed startup Bluetooth inventory could not access D-Bus and aborted; no hardware capability or RF result is inferred from that environment check. Hardware testing was not needed for source synchronization.
- Known gaps remain documented: MeshCore peer-delivery regression and hardware acceptance, Meshtastic messaging, terrain/RF modeling and wider platform validation.


## 2026-12-01 — Mesh Glass, radio dashboard and richer node workspace

- Owner authorized this UI increment while retaining all four existing themes.
  Branch: `feature/mesh-glass-dashboard`. Mesh Glass adds original procedural
  contours, gradient/solid choices, translucent cards and an opaque-panel option.
  Firesky remains default and appearance choices remain session-only.
- Dashboard reads existing MeshCore/Meshtastic state; navigation adds no RF
  command, polling or map-tile request. It exposes available RF settings,
  contact/position counts, message counters, local advertisement observation,
  reconnect/uncertain-send and history state. Battery remains unavailable.
- Node pages group full identity, role, distinct local/remote timestamps,
  contact/advertisement provenance, reported position and navigation. Wide
  windows use independent list/detail scrolling; phones expand inline. Filter,
  removal and disconnect cannot leave selected stale details visible.
- Added six tests spanning 1440×960, 1200×900, 900×600 and 390×844, no added
  commands, live advertisement updates, disconnect clearing, contrast and
  appearance controls. Existing all-theme tests now cover five palettes.
- Validation (from `apps/meshhub_flutter` unless stated):
  - `dart format --output=none --set-exit-if-changed lib/main.dart lib/mesh_theme.dart lib/mesh_glass.dart lib/radio_dashboard.dart lib/meshcore_nodes_view.dart test/glass_dashboard_test.dart test/theme_preview_test.dart` — 7 files unchanged.
  - `flutter analyze --no-pub` — no issues.
  - `flutter test --no-pub --reporter expanded` — **169 app tests passed**.
  - From `packages/meshhub_domain`, `flutter test --no-pub --reporter expanded` — **33 domain tests passed**.
  - `MESHHUB_GLASS_PREVIEWS=/tmp/meshhub-glass-previews flutter test --no-pub test/glass_dashboard_test.dart --reporter expanded` — 6 passed, synthetic dashboard/node exports visually inspected.
  - `flutter build linux --release --no-pub` — successful Linux release.
  - From repository root, `./run-field-test.sh --check` — rebuilt executable found.
  - `git diff --check` — clean.
- Environment: Flutter 3.50.1 / Dart 3.14.0, Linux 7.2.15-4-omarchy. Initial
  sandboxed Flutter startup could not write SDK cache; checks ran with approved
  SDK-cache access. System Bluetooth D-Bus inspection was sandbox-blocked; no
  USB serial device paths were returned. No discovery, pairing, transmission,
  configuration write or flash was attempted.
- Initial responsive tests exposed a PageStorage bool/scroll-offset collision
  inside expanded mobile details; shared storage identifiers were removed.
  The first new fixture also stalled on fake-zone futures; moving fixture
  construction into the real async zone fixed it. Two initial stalled runs
  were stopped; final targeted and full suites passed.
- Physical-radio and other-platform acceptance remains pending. No claim of
  resolving the prior RF delivery issue or completing M1/M6. Personal-photo
  backgrounds and adjustable blur are deferred. See
  `docs/MESH-GLASS-DASHBOARD.md` for the manual checklist and limitations.

## 2026-12-02 — Repeater management preview

- Owner requested provisions to work on a repeater inside MeshHUB. Created
  `feature/repeater-management` from the current clean dashboard branch.
- Added Nodes → Manage repeater for MeshCore repeater contacts. Administrator
  login, exact settings queries and advanced CLI with target/command confirmation
  use the connected companion and the existing serialized BLE exchange.
- Require a stored repeater, unique six-byte key prefix, message reception and
  matching remote administrator proof. Correlate remote CLI replies with echoed
  request prefixes. Local acceptance never becomes a remote success claim.
- Password input clears on submission/disconnect, credential buffers are
  overwritten, administrative traffic bypasses chat/history, pending requests
  have no automatic retry. Disconnect/contact removal clears local access.
- Added seven tests for wire validation, local/remote distinction, wrong peers,
  guest permissions, timeout/late replies, confirmation, live session routing,
  no chat insertion, and desktop/mobile screen interaction. All fixtures synthetic.
- Documented source references, usage, trust boundaries, unsupported operations
  and the physical acceptance checklist in `docs/REPEATER-MANAGEMENT.md`.
- Environment: Flutter 3.50.1 / Dart 3.14.0. Initial sandboxed Flutter startup
  could not update its SDK cache; checks used approved access. Dart formatting
  initially succeeded but exited on blocked telemetry bookkeeping; final format
  verification with approved access passed. Sandboxed `bluetoothctl show` aborted
  without system D-Bus access; `/dev/serial/by-id` was absent. No hardware scan,
  pairing, RF transmission, setting change or flash was attempted.
- Validation (app directory unless noted):
  - `flutter analyze --no-pub` — no issues.
  - `flutter test --no-pub --reporter expanded` — **176 tests passed**.
  - Domain directory: `flutter test --no-pub --reporter expanded` — **33 passed**.
  - Repository root: `dart format --output=none --set-exit-if-changed` on the six
    changed/new Dart files — zero changes; `git diff --check` — clean.
- Early screen tests stalled on fake/real async-zone continuations around BLE
  fixtures and dialog dismissal. Corrected fixture construction and explicitly
  drained both zones; final desktop/mobile cases and the full app suite passed.
- Hardware and other-platform acceptance remain pending. This does not resolve
  the pre-existing RF delivery report, complete M1/M5 or add Meshtastic remote
  administration, direct serial access, backup/restore or firmware flashing.
- Final build/checks: `flutter analyze --no-pub` in the domain package — no
  issues; `flutter build linux --release --no-pub` — successful; repository-root
  `./run-field-test.sh --check` — release launcher bundle found. The running app
  must be restarted to use the rebuilt release. Changes remain local for review.

## 2026-12-02 — Laptop Wi-Fi/TCP connection options

- Owner requested an alternative Wi-Fi laptop-to-MeshCore link and asked whether
  Meshtastic allows the same. Verified official protocol/client/network sources
  and added manual host/IP + port controls for both in Radios & connections.
  Work continues on `feature/wifi-radio-connections`; the previous local repeater
  changes were preserved when creating this feature branch.
- MeshCore TCP default is 5000, with the same companion handshake, channels,
  contact inventory, messaging and repeater tools as BLE. Added an additive
  MeshCore transport interface; existing BLE consumers/tests remain compatible.
- Meshtastic TCP default is 4403 and retains the current read-only configuration
  handshake/metadata scope. Shared the existing configuration-only write guard;
  no Meshtastic mesh/chat/admin write support is implied. Official documentation
  says enabling Wi-Fi disables Bluetooth on supported Wi-Fi hardware/firmware.
- Added bounded, incremental stream framing with distinct protocol markers and
  endian rules, serialized no-replay writes, connect cancellation and disconnect
  handling. MeshCore reconnects only its explicit endpoint without replay;
  Meshtastic retains manual recovery. No automatic BLE/TCP fallback or LAN scan.
- Connection type is visible in status and dashboard. Wi-Fi forms expand on
  demand so Bluetooth discovery/PIN controls remain accessible. Firmware tools
  still block flashing while either radio has an active BLE or network session.
- New tests use actual localhost sockets with synthetic protocol endpoints:
  both handshakes, split/merged frames, size validation, MeshCore repeater query,
  local send acceptance, reconnect/no-replay, uncertain sends, stale Meshtastic
  nonce, configuration-only write enforcement, cancellation and narrow/desktop
  form validation. No physical node was contacted or configured.
- Initial tests exposed fixture delayed-ACK timing with split socket writes;
  disabling Nagle in the synthetic server and using a 200 ms timeout resolved
  the test-only timing issue. Initial full regressions caught always-visible
  network inputs pushing pairing controls and lazy firmware content offscreen.
  Expandable forms restored pairing/navigation; the firmware test now scrolls
  to its section, and network tests open the expansion explicitly.
- Validation, using approved SDK-cache access (from app directory unless noted):
  - `flutter test --no-pub test/radio_tcp_test.dart --reporter expanded` — 11 passed.
  - `flutter test --no-pub test/app_test.dart test/meshtastic_connection_test.dart test/radio_tcp_test.dart --reporter expanded` — final 32 passed.
  - `flutter analyze --no-pub` — no issues.
  - `flutter test --no-pub --reporter expanded` — final **187 app tests passed**.
  - Domain directory: `flutter test --no-pub --reporter expanded` — **33 passed**.
- Documented defaults, setup, TCP trusted-LAN boundaries, source references and
  manual acceptance in `docs/WIFI-CONNECTIONS.md`; updated READMEs and decisions.
  No credentials, remembered endpoints or unencrypted history are persisted.
- Hardware Wi-Fi, RF/repeater and non-Linux acceptance remains pending. No
  firmware, SSID/password, radio setting or pairing changes were made. Existing
  M1/RF-delivery blockers remain open; no broader milestone acceptance claimed.
- Final verification from repository root:
  - `git ls-files -z --modified --others --exclude-standard -- '*.dart' | xargs -0 /home/jbarr/.local/share/flutter-sdk/bin/cache/dart-sdk/bin/dart format --output=none --set-exit-if-changed` — 21 files, zero changes.
  - `git diff --check` — clean.
  - App directory: `flutter build linux --release --no-pub` — successful.
  - `./run-field-test.sh --check` — rebuilt release bundle found. Restart the app
    to use the new connection controls. Source changes remain local for review.


## 2026-12-02 — Compact UI at the default window size

- Owner requested smaller sections. Reduced welcome/empty-state artwork and
  headings, card/panel padding and gaps, corner radii, toolbar height (76→60 px),
  desktop rail widths (84→72 px / 204→180 px expanded), and node-list width
  (380→340 px). Preserved readable body text, platform text scaling and themes.
- Dashboard side-by-side threshold is now 840 px of content width. All six
  readings, session evidence and shortcuts fit the default 1000×700 window.
- Extended existing theme/dashboard responsiveness checks to 1000×700.
  `MESHHUB_GLASS_PREVIEWS=/tmp/meshhub-compact-previews MESHHUB_THEME_PREVIEWS=/tmp/meshhub-compact-themes flutter test --no-pub test/glass_dashboard_test.dart test/theme_preview_test.dart test/app_test.dart test/meshcore_nodes_test.dart --reporter expanded` — **32 tests passed**. Synthetic default-window dashboard, Messages and node previews visually inspected.
- `dart format lib/modern_shell.dart lib/main.dart lib/radio_dashboard.dart lib/meshcore_nodes_view.dart lib/mesh_theme.dart test/glass_dashboard_test.dart test/theme_preview_test.dart` completed. `flutter analyze --no-pub` clean.
- Existing uncommitted Wi-Fi/repeater edits were preserved. This cosmetic
  follow-up remains in the current working tree; unrelated changes were not
  staged, committed or published. No radio operation or desktop config change.
- `flutter build linux --release --no-pub` succeeded; `./run-field-test.sh --check` found the rebuilt local release. `git diff --check` clean. Restart MeshHUB to load the compact UI.


## 2026-12-02 — Channel filter button alignment

- Owner screenshot showed Meshtastic wrapping directly beneath All with no
  row gap. Made All/MeshCore/Meshtastic compact with a shared label style,
  smaller horizontal padding and no width-changing selected checkmark. Added
  8 px run spacing when a narrow window or enlarged text requires wrapping.
  Filtering behavior and selection semantics are unchanged.
- `flutter analyze --no-pub` clean. `flutter test --no-pub test/channel_feed_test.dart test/app_test.dart --reporter expanded` — 15 tests passed. An ephemeral copy of the existing theme-preview harness rendered Channels at 1200×900, 1000×700 and 390×844 across all five themes (4 checks passed); desktop/phone Mesh Glass images visually inspected. The temporary harness was removed after use.
- Existing compact-layout, Wi-Fi and repeater work was preserved. No RF operation.
- `flutter build linux --release --no-pub` succeeded; launcher check found the updated binary. `git diff --check` clean. Restart the app to load the corrected filters.


## 2026-12-02 — Ember Camo replaces Cyberpunk

- Replaced Cyberpunk with Ember Camo in the shared palette, theme menu and
  Settings choices. Used the owner’s supplied image as color inspiration:
  coral orange #ff805e, charcoal #171a19/#262b29, pale gray #b8c0bb and
  off-white #f0f1eb. Retained the shared rounded layout and typography.
  Firesky remains the default; theme selection remains session-only.
- Updated theme documentation, appearance-label expectations and retired-menu
  checks. Existing uncommitted compact UI, Wi-Fi and repeater work preserved.
- `MESHHUB_THEME_PREVIEWS=/tmp/meshhub-ember-camo-previews flutter test --no-pub test/theme_preview_test.dart test/glass_dashboard_test.dart test/app_test.dart --reporter expanded`
  — 20 passed, 1 failed: the Mesh Glass dashboard test at 1000 px expected
  `dashboard-desktop`, but the current content width selects the stacked
  layout. This layout is outside the palette change and was left intact.
  Ember Camo desktop (1000×700) and phone (390×844) previews visually inspected.
- `flutter test --no-pub test/theme_preview_test.dart test/app_test.dart --reporter expanded`
  — 14 passed, including five-theme selection at 1200, 1000 and 390 px,
  retired Cyberpunk absence and minimum 4.5:1 body/muted/button contrast.
- `flutter analyze --no-pub` — no issues. SDK Dart format check of
  `lib/mesh_theme.dart`, `test/theme_preview_test.dart` and
  `test/glass_dashboard_test.dart` — 3 files, no changes.
- Flutter 3.50.1 / Dart 3.14.0. SDK commands required access outside the
  workspace for SDK/cache state. Read-only `bluetoothctl list` could not
  access D-Bus inside the sandbox; no radio interaction was needed or tested.
- `flutter test --no-pub test/glass_dashboard_test.dart --plain-name 'glass controls apply without replacing existing themes' --reporter expanded`
  — 1 passed, including Ember Camo presence in Settings.
- `flutter build linux --release --no-pub` succeeded;
  `./run-field-test.sh --check` found the rebuilt release. `git diff --check`
  clean. Restart MeshHUB and select Ember Camo to use the replacement.
  No commit, push, installation or radio operation performed.

### 2026-12-12 — Repeater link verification and management

- The management screen distinguishes the local companion connection, the companion's acceptance and route mode, and the repeater's administrator login and last reply timestamps.
- Added explicit over-the-air status and telemetry requests, grouped neighbor and GPS queries, and reviewed settings shortcuts. The MeshCore 1.18.0 companion and repeater sources define the status fields and zero-padded over-the-air response formats.
- `flutter analyze --no-pub` passed. A standalone Dart harness passed synthetic login, status and telemetry frames (including RF padding), wrong-peer rejection, timeout, and session reset. Flutter widget tests could not start because the execution sandbox blocks the local test server socket.
- Hardware acceptance remains open. After login, use **Check link / refresh status** and compare the returned timestamp and readings with Cairn OS using the same companion.

### 2026-12-12 — Repeater dashboard

- Replaced expandable management sections with an open dashboard, using two columns on wide windows and a single column on narrow screens. Read-only CLI replies appear alongside the corresponding settings, GPS, and neighbor controls for the active repeater.
- An administrator login requests an initial status read. CLI input is visible by default, and the administrator password starts masked with a reveal control. Configuration changes still use the review dialog.
- Static analysis and the standalone protocol harness passed, including persistence of inline readings during the active session and clearing them on reset. The sandbox still blocks the Flutter widget test server socket. Physical repeater verification remains open.

### 2026-12-12 — Repeater dashboard visual revision

- Used the [Cairn dashboard and node screenshots](https://www.cvhvisuals.com/cairn.html) as references for information hierarchy and card treatment. MeshHub now uses its active theme for the repeater header, tinted surfaces, and adaptive metric grid. Missing readings display an em dash.
- Static analysis passed. The source change is confined to the dashboard presentation. Physical and visual acceptance on the user's repeater remain open.

### Main workspace visual revision

- The landing screen shows separate MeshCore and Meshtastic states and direct access to configured channels, known nodes, and radio status. Recent messages and their existing channel links remain below.
- The navigation rail, workspace background, radio dashboard, and shared panels use the repeater dashboard's theme-aware card styling. The overview tiles reflow on narrow windows.
- Static analysis passed. The widget runner remains blocked by the local socket restriction in the execution sandbox.

### MeshCore node favorites

- A star on each node card saves or removes that node's full MeshCore public key in local application data. The inventory puts starred nodes first and can filter to Favorites. Refreshing the inventory still reads the companion normally.
- Static analysis passed. The standalone SQLite check verified adding, reopening from an independent store, idempotent insertion, and removal without losing other favorites.

### 2026-12-12 — MeshCore send and reply confirmed

- The owner confirmed sending a MeshCore message from MeshHub and receiving a
  reply in the app. Recorded the result in the M1 hardware checklist and on
  [GitHub PR #3](https://github.com/hoksibish/MeshHUB/pull/3#issuecomment-7659575528).
- Remaining Phase 2 work includes a two-endpoint exchange on a recorded build,
  out-of-range and power-cycle recovery, and duplicate or interrupted-send
  checks. Physical Wi-Fi and repeater-dashboard verification also remain open.
- GitHub PR #9 merged the map and node inventory work. PR #10 is open for Mesh
  Glass. The newer dashboard, Wi-Fi, repeater management and favorites work is
  present in the local checkout. Once the current preview is reviewed, the next
  protocol milestone is Meshtastic live messaging. Physical connection and
  firmware readback were already reported.
