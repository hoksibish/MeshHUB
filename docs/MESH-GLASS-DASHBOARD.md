# Mesh Glass and radio workspace — 2026-12-01

This owner-requested UI increment adds Mesh Glass, a radio dashboard and richer
node details. It does not complete a protocol milestone or establish RF hardware
acceptance.

## Try the build

Run `./run-field-test.sh` after closing the previous app instance. Messages
remains the landing screen. Select **Theme → Mesh Glass** or **Settings →
Appearance → Mesh Glass**. Firesky remains the launch default; Firesky,
Ember Camo, Retro 82 and Bliss remain available.

Mesh Glass uses original procedural contour lines, a dark teal gradient,
translucent cards and teal/amber accents. Settings offers Contours, Aurora and
Solid backgrounds, plus Opaque panels. Appearance choices are session-only.
No third-party artwork, source code, photos or desktop configuration is bundled
or changed. Personal-photo backgrounds and adjustable blur are deferred.

Open **Dashboard** in the desktop navigation, use the dashboard toolbar button
on any window size, or select **More/Settings → Radio dashboard**. Readings link
to the existing Radios, Channels, Nodes and Map screens.

## Evidence and behavior

- MeshCore connection reflects the existing initialized session. RF frequency,
  bandwidth, spreading factor and coding rate appear only while connected and
  use existing device readback. No new query/polling operation was added.
- Message receive/local-acceptance counters, reconnect attempts and uncertain
  sends cover the app run. Local acceptance does not imply recipient delivery.
- Battery is explicitly unavailable. No signal, noise floor, unread count,
  estimated GPS fix or invented topology is displayed.
- Nodes/repeaters and reported positions come from the current MeshCore contact
  inventory. Locally observed advertisement time is distinct from the remote
  node's advertised clock. Neither indicates verified reachability.
- History pending/unsaved/error state comes from the existing encrypted-history
  boundary. This screen does not save or transmit anything itself.
- Meshtastic connection/readback state is shown separately, with its existing
  live-messaging limitation. No identities or messages are bridged.

At workspace widths of at least 840 px the dashboard places readings beside
session evidence. Nodes uses a selectable list beside independently scrollable
details at widths of at least 820 px. These are content widths, excluding desktop
navigation. Narrow screens use inline node expansion and stacked dashboard
sections; ordinary phones use a two-column reading grid.

Node details show full public identity, role, contact-list versus advertisement
provenance, reported coordinates when supplied, local observation time, remote
advertised time, unavailable battery/signal labels and Radio details. View on map
uses the existing map workspace and appears only for projectable coordinates.
Opening details does not enable online tiles. Selection resolves against the
current filtered inventory; deletion/disconnect removes stale details. Nodes
and details remain in connection memory.

## Validation and manual review

Automated coverage includes theme preservation and contrast, background/opaque
controls, dashboard values, advertisement updates, no added radio commands,
disconnect clearing, and 1440×960, 1200×900, 900×600 and 390×844 layouts. Existing
node filtering, maps, sends, pairing and encrypted-history tests remain relevant.
Synthetic screenshot exports are opt-in:

```bash
cd apps/meshhub_flutter
MESHHUB_GLASS_PREVIEWS=/tmp/meshhub-glass-previews flutter test --no-pub test/glass_dashboard_test.dart
```

Screenshots use synthetic names/identities and fake transport input; they are not
hardware proof. The desktop and phone dashboard/node previews were visually
inspected. An initial expanded-node scroll storage collision was corrected by
avoiding shared PageStorage identifiers between expansion state and text scroll
offsets. The test session is created in the real async zone to avoid pending
fixture futures in the widget-test clock.

Manual acceptance:

1. Restart the release, select Mesh Glass, try all backgrounds and opaque panels,
   then switch through all four existing themes.
2. Open Dashboard from the toolbar and desktop navigation; follow each shortcut.
3. With an already connected MeshCore radio, compare frequency/preset and node
   counts with Radios/Nodes. No RF probe is required.
4. Select a node on desktop, resize to phone width, filter/search, and check the
   reported position action when available. Details must clear on disconnect.
5. Confirm ordinary channel composition and encrypted history still work in the
   owner's existing workflow. Existing peer-delivery acceptance remains open.

Physical-radio acceptance and other operating systems remain unverified by this
UI change. No scan, pair, send, configuration write or flash was performed.


## Compact default layout — 2026-12-02

The owner requested smaller UI sections at the default 1000×700 Linux window
size. Reduced the welcome banner, section/card padding, large readouts, empty
state artwork, corner radii, toolbar height and desktop navigation width. Body
text and platform text scaling remain intact. Dashboard readings sit beside
session evidence at content widths of at least 840 px, so the six readings and
shortcuts fit the default desktop viewport. The node list is now 340 px wide.
All five themes remain available. Existing responsive tests now include the
actual default window size as well as larger desktop and phone layouts.

Manual review: restart the app at 1000×700, inspect Messages, Dashboard and Nodes,
then switch themes and resize to phone width. Existing Wi-Fi/repeater changes
in the working tree were preserved; this adjustment changes presentation only.
