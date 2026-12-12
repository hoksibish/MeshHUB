# MeshCore repeater management preview

Open **Nodes → select a MeshCore repeater → Manage repeater**. Connect a MeshCore
companion in Radios first. The repeater must be in that companion's stored
contacts, with a unique six-byte public-key prefix. Advertisement-only nodes
explain how to add the contact using the official client. Meshtastic remote
administration and a direct USB/serial repeater console are not implemented.

Enter the repeater administrator password and select **Log in over mesh**.
A blank password requests existing ACL access. This sends RF traffic through
the selected companion; merely opening the screen sends nothing. A local
companion acknowledgment does not unlock administration: a matching remote
administrator login reply is required. Guest and legacy non-admin login replies
do not unlock commands. The application does not change the companion's settings.

The Connection card shows the local companion state, confirmed administrator
login, the last verified repeater reply time, and the last request's direct or
flood delivery mode when reported by the companion. If the local send fails,
the app reports the available companion error code. If local acceptance is
followed by silence, it reports a repeater response timeout.

Repeater measurements appear in an adaptive grid of metric cards. An em dash means no status value has been received in the current session. The card palette follows the active MeshHub theme.

A verified login requests live status over LoRa. **Check link / refresh status** repeats that read on demand.
A valid reply updates the timestamp and displays the repeater's battery, uptime,
RSSI, SNR, noise floor, packets, queue, airtime and receive errors. Those RF
measurements are the repeater's own last readings. Telemetry reads supported
Cayenne LPP voltage, temperature, humidity and pressure values on demand.
Status and telemetry remain timestamped while another request runs.

Settings, Neighbors and GPS show the last values returned in this session alongside individual read controls. Those panels, status and telemetry are visible directly on the dashboard.
Edit settings prepares reviewed writes for name, transmit power, repeating and
advert intervals. The Remote CLI and edits show a confirmation with the full repeater
identity, command, reconnect impact and recovery guidance before transmission.
Record existing values before changing them; query again after a change to
verify the value. Radio, password or routing changes can cut off remote access;
physical access or the official client may be needed to recover. There is no
automatic backup, rollback, retry, firmware flashing or interpreted success
state. Firmware errors are displayed as repeater replies.

## Protocol and lifecycle

Source: official MeshCore [Companion 1.18.0 MyMesh.cpp](https://github.com/meshcore-dev/MeshCore/blob/companion-v1.18.0/examples/companion_radio/MyMesh.cpp)
(`CMD_SEND_LOGIN`, `CMD_SEND_TXT_MSG`, `onContactResponse`, `onCommandDataRecv`),
[repeater implementation](https://github.com/meshcore-dev/MeshCore/blob/companion-v1.18.0/examples/simple_repeater/MyMesh.cpp)
(`handleCommand`, `onPeerDataRecv`) and
[CommonCLI](https://github.com/meshcore-dev/MeshCore/blob/companion-v1.18.0/src/helpers/CommonCLI.cpp).

- Login: command 26, full 32-byte public key, at most 15 UTF-8 password bytes.
  Empty passwords are allowed; NUL is rejected. The companion supplies RF framing.
- Status: command 27 with the full public key. Push 0x87 contains the six-byte
  prefix and the 56-byte MeshCore 1.18 repeater stats structure. Telemetry:
  command 39 with three zero bytes and the full public key. Push 0x8B provides
  the key prefix and sensor payload. One request is outstanding at a time.
- Commands: command 2, text type 1 (`TXT_TYPE_CLI_DATA`), attempt zero, direct
  contact prefix and a timestamp. Companion 1.18.0 substitutes its unique RTC
  timestamp to avoid replay rejection. The UI requires a stored repeater;
  ordinary chat and protocol encryption remain separate.
- Commands include the repeater's supported `xx|` echo prefix. Only a v3 CLI
  reply with the expected peer and request prefix completes the operation.
  This uses 3 of the existing 133 text bytes, leaving 130 for the user command.
  Tags are not reused during the application lifetime; after 256 commands,
  restart MeshHUB. Firmware that does not echo prefixes will time out.
- Local commands use the existing serialized BLE exchange. One remote operation
  is permitted at a time; regular sends wait until it finishes. The receive
  drain can continue, allowing queued CLI replies to reach the manager.
- Remote response timeout is 45 seconds after local acceptance. Missing,
  malformed or disconnected exchanges become uncertain and require reconnect;
  no command is replayed. An uncertain operation may have changed the repeater.
  Remote login pushes carry a contact prefix, not a unique app request ID;
  firmware/mesh replay protection remains part of the trust boundary.
- Disconnect, radio change and contact deletion clear local authentication and
  responses. Clearing local state does not revoke an ACL entry on the repeater.
- Password input is obscured and cleared on submission/disconnect. The encoded
  password buffer is overwritten after local submission completes. Dart strings,
  transport buffers and OS memory cannot be guaranteed to be securely erased.
  The password is masked by default and can be revealed while entering it. CLI input is visible by default with an optional visibility toggle.
  CLI requests/replies bypass chat, message counters and encrypted history. The
  latest reply stays in connection memory and may contain sensitive settings.

## Manual acceptance (owner hardware required)

1. Connect the intended companion and verify compatible RF settings and stored
   repeater identity independently. Open Manage repeater and confirm no RF send.
2. Log in using an authorized administrator password. Verify local acceptance is
   distinct from a remote login response. Test a wrong password and guest access.
3. Check the link and compare the returned metrics, timestamp and settings
   with Cairn OS or the official client. Unsupported commands must show an error, never fabricated values.
4. Preview a reversible name change. Cancel first and verify no send; then
   approve, inspect the response, read back and restore the original name.
5. Disconnect during a command. Confirm no retry, cleared authentication, no
   automatic resubmission on reconnect, and no administrative content in history.
6. Test desktop and narrow/mobile layout, keyboard navigation and long replies.

Automated fixtures are synthetic. No physical repeater, RF delivery, credential
acceptance, firmware compatibility matrix or remote settings change has been
validated by this implementation work. Existing M1 peer-delivery acceptance and
reported messaging RF regression remain open. This owner-requested management
slice does not establish acceptance of the complete M5 milestone.
