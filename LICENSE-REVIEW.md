# Dependency and license review — M0

- Project source: **no project license selected**. Public visibility does **not** grant permission to reuse or redistribute the code; owner must choose a license before an open-source release. The generated package's `TODO` license placeholder was removed rather than presented as a real license.
- Flutter 3.50.1 / Dart 3.14.0 and `material_ui` 1.11.1: Flutter/BSD-style license; confirm bundled notices before redistribution. https://github.com/flutter/flutter/blob/stable/LICENSE ; https://pub.dev/packages/material_ui/license
- `flutter_lints` 6.0.0 and `flutter_test` from Flutter SDK: development/test dependencies only; review transitive notices at packaging time.
- `bluez` 0.9.0 (MPL-2.0) is an M1 Linux app dependency for read-only discovery and future pairing/GATT research. Its transitive `dbus` dependency is also included; review resolved dependency licenses and MPL notice/source obligations before distributing an app bundle. No Heltec connection has yet been validated. https://pub.dev/packages/bluez/license
- `bluetooth_low_energy` 6.2.1 (MIT) is a research candidate only, **not** an app dependency. https://pub.dev/packages/bluetooth_low_energy/license

Before an open-source release, audit the exact resolved `pubspec.lock`, native bundle licenses, attribution and copyleft obligations. The owner explicitly approved public repository visibility and this M0 push/PR, overriding the handoff's private-first preference; source remains unlicensed pending a separate owner decision.

## Map preview dependencies and data — 2026-11-28

- `flutter_map` 8.3.2: BSD-3-Clause; pure Flutter map renderer. `latlong2` 0.10.1: Apache-2.0. `http` 1.6.0: BSD-3-Clause. Preserve notices for their exact resolved transitive dependencies when packaging. `path_provider` and its platform implementations are brought in by the renderer's cache.
- `sqlite3` Dart bindings 2.9.4: MIT; the Linux map reader uses the host's SQLite shared library (SQLite is public domain). No new SQLite binary is bundled. Other OS targets require a native dependency packaging review.
- Basemap data/style licenses are separate from library/source licensing: OpenStreetMap data ODbL; OpenTopoMap cartography CC BY-SA 3.0 with OSM/SRTM attribution. Required attribution is visible in the app; provider terms and scaling/offline restrictions are recorded in `docs/MAPS.md`.
- An offline file/custom tile endpoint does not grant a redistribution license. No third-party tiles or actual node coordinates are committed; tests use synthetic metadata and transparent fixture images. Public tile services are interactive defaults, not an approved bulk-download/distribution backend.
