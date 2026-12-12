# MeshCore node and repeater inventory

The Nodes screen reads the connected MeshCore companion's stored contacts automatically after its channel read. Refresh nodes repeats that local read. It displays names, public identities and advertised roles, sorts starred nodes first and repeaters first within each group, and offers search, Favorites, and Repeaters only filtering. Nodes remain in memory for this connection; disconnect, connection loss or switching radios clears them. Meshtastic node inventory remains unsupported; MeshCore reported positions are available in the [map preview](MAPS.md).

## Evidence and limits

- A stored contact can be imported or old. It does not prove that a node is nearby, online or currently reachable.
- Advertised time is the remote node's timestamp. It is labeled separately from the local time at which MeshHub observed an advertisement notification during this session. Zero timestamps are unknown. No age threshold turns a node green/online.
- Advertisements can be relayed. Neither an advertisement nor a saved outbound route proves a direct link or current coverage. This implementation does not expose route counts as received hops.
- Signal, battery and location are not inferred. Contact GPS coordinates are now retained in memory for the [map preview](MAPS.md); path bytes are discarded. Node names and contact details stay in memory. Starring a node saves its public key in local app data so the star reappears when a connected radio reports that node again. Favorites are independent of the radio contact list and do not transmit over RF.
- Leave the companion connected for new advertisements. Repeater and companion must use compatible MeshCore settings, and the repeater must advertise. The radio's contact policy, capacity and received advertisements determine what it reports; MeshHub does not change those policies or add contacts on the radio.

## Protocol sources and sequencing

Verified against official [Companion 1.18.0 MyMesh.cpp](https://github.com/meshcore-dev/MeshCore/blob/companion-v1.18.0/examples/companion_radio/MyMesh.cpp), especially `writeContactRespFrame`, `onDiscoveredContact`, `CMD_GET_CONTACTS` and the contact iterator. Role values are documented in the official [Companion Radio Protocol](https://github.com/meshcore-dev/MeshCore/wiki/Companion-Radio-Protocol). Timestamp provenance is defined in [ContactInfo.h](https://github.com/meshcore-dev/MeshCore/blob/companion-v1.18.0/src/helpers/ContactInfo.h).

- Only local command `GET_CONTACTS` (`[4]`) is added. No RF discovery request, self-advertisement, login, telemetry request, contact write, settings write or RF test message is sent.
- Hold the existing command queue through start (`2`), zero or more contact records (`3`), and end (`4`). Subscribe before writing. Other message/channel commands cannot interleave with the contact read, while asynchronous push notifications remain handled separately.
- Contact records are exactly 148 bytes for this pinned firmware. Parse the 32-byte public key, role, NUL-terminated UTF-8 name, remote advertisement timestamp and optional usable contact coordinates. Validate byte ranges, identity, lengths, list framing, count and duplicate full keys. Unknown role values remain unknown rather than guessed.
- Publish a complete snapshot only. Preserve previous entries with a stale-data error on malformed completed snapshots. A fixed 60-second deadline and bounded record count prevent unbounded accumulation. If a read does not finish, require reconnect before another contact read because there is no response request ID. This avoids admitting late records as a newer snapshot. Normal messaging remains available.
- New-advertisement pushes (`0x8a`) provide full contact metadata. Key-only advertisement pushes (`0x80`) record local observation time and coalesce a local refresh over 750 ms. Deleted-contact (`0x8f`) events remove entries, including during a pending snapshot; contacts-full (`0x90`) warns that nodes may be missing. No automatic contact changes or RF probes are introduced.

## Verification and physical acceptance

Automated synthetic tests exercise parsing, contact roles, complete/empty lists, malformed/duplicate/oversized/truncated lists, command serialization, late responses, disconnection, deletion during reads, advertisement updates, coalesced local refresh, and desktop/phone search/filter/details layouts. Existing pairing, send, encrypted history and composer tests must continue to pass. These tests do not demonstrate the owner's repeater reception.

Manual acceptance with the owner's equipment:

1. Restart the rebuilt app. Disconnect competing companion apps, connect the MeshCore radio through Radios, then open Nodes. Compare the stored list with the official companion app in a separate session. Do not publish names, keys or coordinates in test logs.
2. Select Repeaters only and search for the known repeater's name. Expand it and check the public-key identity locally; matching names alone are insufficient identity evidence.
3. Wait for a real repeater advertisement. Confirm its node entry updates once, Last heard by this app gains a local observation time, and the advertised timestamp stays labeled as the node's clock. Absence is not evidence of no RF coverage.
4. Refresh while receiving ordinary traffic; confirm messages remain functional, with no extra outbound RF sends from this feature. Do not send test messages without explicit owner direction.
5. Disconnect/reconnect. Confirm previous node entries disappear until the selected radio reports them again, including when selecting a different radio. Check empty-list and failed-read guidance.

Physical comparison and real repeater advertisement observation remain pending owner acceptance. M1 RF send/receive acceptance remains separate and unresolved.


## Rich node workspace — 2026-12-01

The same inventory now supports a selectable desktop list/detail layout and
expanded phone cards. Role, public key, contact/advertisement source, distinct
local/remote times and reported coordinates are grouped into a detail page.
Battery and signal remain unavailable. View on map and Radio details use existing
navigation; opening details issues no additional command. Selection resolves
against the current filtered list and disappears when the contact is removed or
the radio disconnects. See [Mesh Glass and dashboard](MESH-GLASS-DASHBOARD.md).
