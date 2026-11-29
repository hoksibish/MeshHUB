# Map preview: worldwide streets, topo and offline packages

The Map section now contains an interactive Flutter map, rather than a placeholder. This is a first map slice, not completion of the terrain/RF-planning milestone. The Linux build is the validated software target; Meshtastic positions, location editing, routes, elevation profiles, Fresnel zones and RF coverage predictions are not implemented.

## Sources and worldwide deployment

| Source | Use in this preview | License and deployment implications |
| --- | --- | --- |
| OpenStreetMap Standard | Streets, worldwide Web Mercator; native zoom 0–19 | Map data is ODbL; visible contributor attribution and license link. Public tiles are best effort, not a large deployment backend. No offline downloads/prefetch. |
| OpenTopoMap | Topographic background, native zoom 0–17 | OSM + SRTM; cartography CC BY-SA 3.0. Visible data/style attribution and license link. Service availability/detail varies; no mass downloads. |
| Custom HTTPS raster XYZ | Organization-managed provider or self-hosted tiles | Runtime URL, attribution and maximum zoom are configurable in Map options. Operator must supply a licensed source and meet its service terms. Localhost HTTP is supported for a local tile service. |
| Local raster MBTiles | Offline street or topo package from a licensed publisher/self-hosted render | Read in place, with publisher attribution retained. No public-server scraping, upload, replication or tile downloads. |

Coverage/detail/age vary by source and region. Web Mercator excludes the polar caps (beyond approximately ±85.0511°). Coordinates are WGS84; map navigation works in both hemispheres and across longitudes. Regional offline packages that cross the date line must be split into separate west/east packages for this initial reader.

Public tile servers are defaults for modest interactive preview use. Before broad deployment, choose an operated/contracted tile backend and confirm capacity, service terms, update cadence, data licensing and geographic coverage. The renderer does not bind the app to a commercial account or an Oklahoma/US-only dataset. Custom-source settings remain session-only; deployment provisioning and persistent source configuration are future work.

Official sources reviewed on 2026-11-28:

- [OSM tile policy](https://operations.osmfoundation.org/policies/tiles/): identifies the required endpoint, User-Agent, attribution and HTTP caching; prohibits offline/prefetch downloads.
- [OpenStreetMap copyright](https://www.openstreetmap.org/copyright): ODbL and contributor attribution.
- [OpenTopoMap usage/about](https://opentopomap.org/about#verwendung) and [official source](https://github.com/der-stefan/OpenTopoMap): OSM/SRTM provenance, attribution, CC BY-SA cartography, no availability guarantee and no excessive server load. The official page was read directly because its legacy encoding prevented the text browser from decoding it.
- [flutter_map 8.3.2](https://pub.dev/packages/flutter_map/versions/8.3.2): BSD-3-Clause, pure Flutter renderer with Linux support. Built-in HTTP-aware tile caching is used for the built-in public sources; zero pan/keep buffers avoid fetching outside the viewed area. Retina prefetch is not enabled.
- [MBTiles 1.3](https://github.com/mapbox/mbtiles-spec/blob/master/1.3/spec.md): raster format, metadata, bounds and XYZ-to-TMS row inversion.

OpenFreeMap was also evaluated as a future vector option. It is not used by this raster renderer. Its [current offline terms](https://openfreemap.org/) allow limited user-initiated downloads, but adding it requires vector rendering/styles and a separate bounded download workflow. No provider account or paid plan was created.

## Using the map

1. Restart the current build and open Map. No online tile request occurs at app launch or merely opening the map. Enable Online map tiles to fetch the current view, or use Map options → Open offline map.
2. Choose Streets or Topographic. Pan, zoom, use the scale bar, or choose Map options → Go to coordinates (`latitude, longitude`). This moves the viewport; it never changes a node's position.
3. Connect the MeshCore companion through Radios. Contacts with usable reported positions appear as pins. Fit nodes frames visible pins; Repeaters only filters by reported role. Expand a node in Nodes and select View on map to focus it.
4. Select a pin for its reported coordinates, role, remote advertisement timestamp and local observation time. An entry may be old, imported or manually configured, with unknown accuracy. It is not a verified live GPS fix, a direct RF link, a measured distance or coverage.
5. Map credits remains available, with visible attribution under every loaded background. Network errors show a generic message and Retry tiles. No fallback provider is silently contacted.

Coordinates are parsed from signed MeshCore contact GPS microdegrees and kept only in the connection's volatile contact model. Invalid coordinates and the ambiguous unset `(0, 0)` pair are omitted. A valid point beyond the Mercator latitude limit remains unplotted rather than being moved to a fabricated position. Unknown positions are counted. Disconnect/loss/switching radios clears pins along with the contact list. No laptop geolocation, geocoding service, radio configuration change or RF transmission was added.

Map viewport/source/filter choices and an open offline-package handle survive navigation between app sections, but not app restart. They are not written alongside message history. The viewport remains wherever the user pans after the initial view/explicit fit action; incoming advertisements update markers without repeatedly moving the camera.

## Offline raster MBTiles

Use a legally obtained/exported `.mbtiles` raster archive. The app does not generate or download one. Choose a file using the optional Zenity browser or enter an absolute path. Opening it selects Offline package and frames its coverage. Switching back to a network background is an explicit source selection, subject to the Online map tiles switch. Closing an offline package disables online tiles instead of silently contacting a server. The original file is neither copied nor deleted.

Supported package requirements for this preview:

- SQLite `metadata` and `tiles` interfaces, PNG/JPEG/WebP format; no PBF vector packages.
- Metadata: `name`, `format`, `bounds` (west,south,east,north), `minzoom`, `maxzoom` (integer 0–22), and attribution. Missing attribution can be supplied in the open dialog. Attribution HTML is reduced to plain text while preserving link destinations.
- Rectangular non-date-line-crossing bounds within Mercator latitude limits. Missing/out-of-range/bad metadata is an explicit error; the app does not guess coverage.
- Standard MBTiles/TMS tile rows, at most 2 MiB encoded bytes and 1024×1024 decoded pixels per tile. Missing, oversized or corrupt tiles stay blank with a package coverage/zoom notice and no network fallback.

A worker isolate opens SQLite read only and sets `query_only` and `trusted_schema=OFF`. Queries bind coordinates, do not execute package metadata, and are bounded in size/time. Import/open and tile-read deadlines keep the UI responsive. Large/unsupported/corrupt packages can fail validation; this is not an archive provenance or signature guarantee. Linux requires `libsqlite3.so`, which is present on this Omarchy host. The reader is pinned to sqlite3 Dart bindings 2.9.4 to use the installed system SQLite rather than introduce a new bundled database build. Other target platforms need their own native SQLite packaging/acceptance.

## Privacy, storage and known gaps

Online map servers receive IP addresses and the geographic tile area being viewed. Node names, public keys, messages and precise position records are drawn locally and are not included as API payloads or query parameters. Approximate node areas can still be inferred from viewed tiles. The map can be used with online tiles off or entirely from a local package.

Built-in-source HTTP tile caches live in the OS application cache and can reveal previously viewed map areas. They follow server caching rather than guaranteeing offline availability. This ordinary cache is not an offline-region download feature. Custom-source persistent caching is disabled to avoid writing optional URL tokens to disk; the source operator must supply terms compatible with this mode. URLs/settings stay in session memory. Map errors are redacted before the renderer can log a failing tile URL. No map analytics, accounts, position persistence, background tile downloads or provider fallback were added.

This does not implement a region downloader/library, vector MBTiles/PMTiles, tile expiry management UI, satellite imagery, address search, live Meshtastic coordinates, DEM terrain, elevation lookup or RF planning. Topographic contour/hillshade imagery alone does not supply the numerical terrain data required for those calculations.

## Acceptance

Automated tests use synthetic contacts, local synthetic packages and fake tile responses, never the owner's coordinates or public-server bulk requests. They cover signed coordinate decoding, missing/polar positions, package attribution/immutability/TMS conversion/limits, source validation, online opt-in, provider switching, marker provenance, disconnect clearing and desktop/narrow/short-window layouts.

Manual Linux checks after rebuilding: open Map; confirm network off by default; enable Streets and Topographic in turn; pan/zoom and check attribution; compare a radio-reported repeater position locally; open a licensed raster package and disconnect the internet; verify included tiles and explicit blanks outside coverage; switch screens and return; disconnect the radio and confirm pins clear. Do not publish screenshots with real node positions/names. Actual radio-coordinate accuracy, global provider performance and other OS targets remain physically unverified.
