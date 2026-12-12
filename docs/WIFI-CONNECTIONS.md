# Laptop-to-radio Wi-Fi connections

MeshHUB now offers a manual IP/hostname and port connection for **both** protocols
in **Radios & connections**. These are local-network TCP connections. The laptop
may use Wi-Fi or Ethernet to reach the radio; mesh traffic still travels over
LoRa. Neither protocol is bridged to the other.

| Protocol | Default TCP port | MeshHUB functionality over TCP |
| --- | --- | --- |
| MeshCore | 5000 | Companion identity/configuration handshake, channels, contacts, messaging, repeater tools, existing bounded reconnection |
| Meshtastic | 4403 | Device identity/configuration handshake and metadata; same read-only preview as Bluetooth |

## Setup and use

1. Configure the node's Wi-Fi using its supported official client/firmware setup
   process. A Wi-Fi chip alone does not mean the installed firmware exposes a
   TCP companion interface. MeshHUB does not set SSIDs/passwords, enable Wi-Fi,
   flash firmware or create an access point for this connection option.
2. Connect the laptop to a trusted network that can reach the node. Find its IP
   from the node/router or use a hostname supported by your system. Internet
   access is not needed. Network client isolation/firewalls can prevent access.
3. Open Radios & connections and disconnect the current radio of that protocol.
   Under the intended protocol, expand **Connect … over Wi-Fi**, then enter
   **Radio IP address or hostname** and the
   TCP port, then select **Connect … via Wi-Fi**. Supply a hostname/IP without
   `http://`, paths or credentials; IPv6 literals are entered without brackets.
4. Wait for the protocol handshake, not just a socket connection. MeshCore reads
   the same public identity, firmware, channel and contact data as BLE.
   Meshtastic verifies a fresh configuration nonce and node number.
5. MeshCore repeater management remains **Nodes → repeater → Manage repeater**.
   Wi-Fi replaces the laptop-to-companion BLE hop; the remote repeater is still
   reached over the mesh. It does not give every repeater a direct Wi-Fi API.

Both TCP links are unencrypted and have no added TLS/login gate in MeshHUB.
Treat the LAN as trusted; do not forward these ports onto the Internet. LoRa
channel encryption does not protect the laptop-to-radio TCP connection. No
Wi-Fi credentials are requested or saved by this feature, and endpoints stay
in session/form memory only. No automatic LAN scans or transport fallback.

Meshtastic's official network documentation states that enabling Wi-Fi disables
Bluetooth and that ESP32 Wi-Fi operates as a client, without SoftAP mode. Use a
reachable local router/access point or suitable laptop hotspot, rather than
assuming the Meshtastic node itself creates a Wi-Fi network. Close conflicting
clients before connecting; MeshCore Companion's upstream TCP implementation
replaces its existing TCP client when another connects.

## Implementation and evidence

- `RadioTcpEndpoint` validates explicit hosts and ports; protocol constructors
  select independent framing. No BLE service/PIN check is used on a TCP path.
- MeshCore: `<` outbound / `>` inbound, 16-bit little-endian payload length,
  maximum 176 payload bytes. The `MeshCoreTransport` interface widens the session
  boundary while preserving existing BLE call sites and the test factory API.
  The existing candidate class name is retained for compatibility; an optional
  endpoint explicitly identifies network candidates and does not prove identity.
- Meshtastic: `94 c3`, 16-bit big-endian length, maximum 512 bytes. The existing
  read-only link contract is reused, including an identical configuration-only
  write guard. A bounded 1024-frame FIFO bridges TCP push events to the existing
  drain loop; overflow disconnects instead of allocating unbounded memory.
- Incremental parsers handle split headers/payloads and coalesced frames. Invalid
  sizes terminate the connection. Socket connect/write waits are bounded at
  ten seconds; closing during connect destroys a late socket. No write replay.
- MeshCore retries the explicitly chosen endpoint using existing backoff, then
  redoes its handshake. It never resends chat or repeater administration on
  reconnect. Meshtastic retains manual reconnection. Repeater authentication
  clears when the companion link drops.
- Synthetic loopback tests exercise real Dart sockets with both protocol
  handshakes, request framing, repeater login/query, local message acceptance,
  reconnect without replay, uncertain sends, stale Meshtastic nonces, refusal of
  unsupported writes, cancellation and responsive input validation. These tests
  do not use, discover or transmit to physical radios.

Primary references checked 2026-12-02:

- [MeshCore Companion 1.18.0 TCP framing](https://github.com/meshcore-dev/MeshCore/blob/companion-v1.18.0/src/helpers/wifi/SerialWifiInterface.cpp)
- [Official MeshCore JavaScript client: TCP/Wi-Fi support and port 5000](https://github.com/meshcore-dev/meshcore.js)
- [Meshtastic network configuration: hardware, Wi-Fi/Bluetooth behavior, client mode](https://meshtastic.org/docs/configuration/radio/network/)
- [Official Meshtastic TCP client: port 4403](https://github.com/meshtastic/python/blob/master/meshtastic/tcp_interface.py)
- [Official Meshtastic stream framing](https://github.com/meshtastic/python/blob/master/meshtastic/stream_interface.py)

## Physical acceptance checklist

- Verify the installed firmware supports TCP; record firmware/model/transport
  without storing credentials, channel keys, private messages or personal IPs
  in public logs.
- Connect by IP/default port for each available protocol and compare reported
  metadata with the official client. Try hostname/custom port where supported.
- MeshCore: verify channel/contact reads, authorized send/receive with a second
  endpoint and an authorized repeater login/query. A local send acknowledgment
  is not peer receipt. The existing RF-delivery investigation remains open.
- Unplug or isolate the Wi-Fi node mid-session and mid-send. Verify cleared
  readiness, uncertain outcome, correct reconnect policy and no duplicate sends.
- Meshtastic: confirm Wi-Fi/Bluetooth switching behavior on the installed build,
  nonce handshake, metadata readback and manual recovery after a dropped link.
- Check narrow/desktop layouts, validation errors, disabled controls during
  connection, cancellation and switching back to Bluetooth after disconnect.

Physical Wi-Fi radios, RF exchange, real repeater operations, mobile platforms
and firmware compatibility beyond source-backed framing remain unvalidated.
This adds a requested transport slice; it does not complete M1/M2/M4/M5 gates.
