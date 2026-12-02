# First Steps tired traveller · 6. Solo-first local LAN play

**Owner** Codex · **Checkpoint** 6 of 6 · **Status** Implemented and verified on Windows and the Galaxy Tab S11 Ultra under delegated review. Fold5 and live network restoration remain open.

**Sequence approval.** The user approved the six-checkpoint sequence on 2026-12-02 and later asked Codex to continue autonomously without computer use. Windows checks ran headlessly, and USB ADB drove the separately installed S11 test build.

## Player intent and boundaries

Pressing the existing **Play** button enters the normal solo game and automatically starts a real, transport-capable thin authoritative server, even when there is no network and no second player. There is no host/online activation step and the button remains labelled **Play**. If LAN connectivity becomes available while the game is running, the server becomes reachable without restarting the game or toggling a setting. A joining player can choose **Join by IP** to connect to a friend’s already-running First Steps save. The host owns the save and shared world. Both Windows and Android can host, and a disconnected peer can rejoin and recover its own inventory/XP without duplicating actions.

This is explicit-IP LAN play. Do not add matchmaking, public servers, relay/NAT traversal, automatic discovery, a separate dedicated-server product, a new account service, or an in-game **Host**/**Enable LAN** action. Preserve the existing solo flow and save format through an intentional migration.

## Approved rules and technical decision

- Keep the current [ColonyWorld](../features/colony/colony_world.gd) command path as the source of truth. Bind transport identity to a stable participant/player ID; never trust a client-supplied actor ID or persist a runtime PeerID as a player identity.
- Shared records include placements, traveller stage, bin stock, villager jobs, and world time. Private records include each player’s inventory and progression. The bench checkpoint’s approved actor-only XP rule remains in force; a joining player sees the shared seated traveller but does not receive another player’s award.
- A fresh join or reconnect receives a host snapshot and ordered changes. Duplicate request IDs replay the accepted result; stale/missing revisions request a new snapshot. Disconnect alone does not reset, refund, or recommit the host save.
- Use Godot’s built-in `ENetMultiplayerPeer` for explicit-IP LAN unless the compatibility probe disproves it. `Play` must start a real server endpoint, not just the local authority adapter or a test harness. Start it even when the network is absent; bind or automatically reconnect the transport as a LAN interface becomes available, preserving the same loaded world and save without a user action. No third-party plugin is planned: the current project targets Godot 4.7 Mobile and ENet/high-level multiplayer are built in, avoiding extra maintenance and license obligations beyond Godot’s MIT-distributed engine. Verify both export templates. Godot’s [4.7 high-level multiplayer guide](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html) specifically requires the Android `INTERNET` permission for networking; inspect the project’s Android preset and signed export before testing. This is a local design choice, not a claim that the feature has been implemented.

## Dependencies and starting files

- [Colony multiplayer readiness](2026-12-02-colony-demo-11-multiplayer.md) already verifies two in-process clients through the common command path; this checkpoint adds actual running Windows/Android hosts and clients, menu entry, connection failure, and peer reconnect.
- Start from [command host](../features/colony/session/colony_command_host.gd), [client state](../features/colony/session/colony_client_state.gd), [ColonyWorld](../features/colony/colony_world.gd), [world save](../features/colony/colony_save_store.gd), [main menu controller](../ui/menu/scripts/main_menu.gd), and [Atlas postcard](../ui/menu/atlas/atlas_postcard.gd). Inspect current call sites and exports before changing them.
- Reuse [two-client tests](../tests/test_colony_two_client.gd), [source authority tests](../tests/test_colony_source_authority.gd), [progression authority tests](../tests/test_colony_progression_authority.gd), [menu flow](../tests/test_menu_level_flow.gd), and the [Windows/Fold5 evidence](2026-12-02-tired-traveller-01-device-baseline.md).
- Check the [Godot 4.7 networking documentation](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html) for supported API/Android permission requirements and [Godot licensing](https://godotengine.org/license/) for distribution notice. Keep discovery, host, join, reconnect and error states in the existing UI and transport owners.

## Tasks

- [x] Keep the existing button labelled **Play**. Loading the normal solo world starts the ENet listener and authority with or without a guest. If the port is occupied, local play continues and shows that LAN is unavailable.
- [ ] Ensure the server becomes LAN reachable automatically when network connectivity appears after `Play`; test interface availability at startup and after play begins. Do not add a host/online enable toggle or extra activation step.
- [x] Add **Join by IP** to the First Steps postcard. Validate IPv4 entry and report connection failures, host closure and protocol mismatch in the interface.
- [x] Reuse the host command adapter and validate actor binding, reach, permissions, inventory, occupied sites, expected revisions, rate limits, and accepted request replay on the host. Keep snapshots versioned and scope private XP/inventory to their owner.
- [x] Support peer disconnect and reconnect to the running save. Restore shared state and personal inventory, shortcuts and XP. A sequence gap requests a new snapshot and the command host handles replay.
- [ ] Test both host directions with real exported applications: Windows host + Fold5 Android join, then Fold5 Android host + Windows join. In one run, start `Play` while LAN is unavailable, make LAN available after gameplay starts, then join by IP without restarting/toggling the host. Verify local firewall/Wi-Fi reachability and Android networking permission. Repeat the solo single-player launch on both platforms.
- [x] Verify both views show traveller discovery and rest, the host save reopens with the shared project complete, and the non-building player’s inventory and XP stay private.
- [ ] Update gameplay and technical docs for the explicit LAN boundary, offline default, host-owned save, Android permission, recovery behavior, and actor-only credit. Run gameplay, authority, menu, export, and live LAN checks; attach logs/captures/build hashes.
- [ ] Review with the user, apply and retest adjustments, then close the final checkpoint with a dedicated reviewed commit/push. Report commit and remote confirmation.

## Player-visible acceptance

The button remains **Play**. Pressing it always reaches the same solo First Steps experience and save while starting the real thin server, with no internet required. If LAN becomes available later, another player can Join by IP without a host restart or activation step. Either Windows or Fold5 can host; the other device can join, disconnect, and rejoin. Both players see the same accepted bench and resting traveller, but only the acting builder receives their own one-time Colony Craft XP. Returning to solo or reopening the host save keeps all committed state.

## Evidence to record

Attach normal offline flows, Windows-host/Android-client and Android-host/Windows-client runs, app/package/build identifiers, network/permission/firewall conditions, connection/reconnect logs, snapshot/revision traces, replay/authority outcomes, per-player inventory/XP before and after, shared stage/placement records, test output, and all player-facing errors. Record platform, build, engine, renderer, route and save conditions without requiring per-run save hashes.

## Review and next action

The user authorized advancing autonomously while they play. Retain the Fold5 and live network-restoration checks on the tracker until a device session can cover them. Confirm the dedicated commit on the tracking branch and report the coverage that passed.

## Dated record

**2026-12-02 · Planning.** The user-approved boundary is solo-first, explicit-IP local LAN with a live existing save and both platforms able to host. Godot built-in ENet is the planned minimum-dependency choice; Android permission and export compatibility remain verification tasks.

**2026-12-02 · Scope correction.** The button stays **Play** and automatically starts a real thin server even offline. The host needs no separate activation. If LAN appears after launch, the live server must become reachable without restarting or toggling a setting; **Join by IP** is the optional action for the other player.

**2026-12-02 · Implementation and verification.** Registered [ColonyLan](../features/colony/session/colony_lan_runtime.gd) as the Godot ENet autoload (UDP 24777 by default). [First Steps](../levels/first_steps/scripts/first_steps_colony_session.gd) bridges guest intents through the same authoritative [colony commands](../features/colony/session/colony_command_host.gd) as the host. The host streams cells around players and sends each guest scoped shared state and their own private state. The [Atlas dialog](../ui/menu/atlas/atlas_join_dialog.gd) accepts the host IPv4 address, and Pause shows host LAN addresses. Guest credentials live in the joining build's profile. The save stays with the host.

- Godot 4.7.2 Windows headless. The core gameplay suite passed 395 checks with zero failures and empty stderr. [Transport](../tests/test_colony_lan_transport.gd) passed 15 checks over real ENet, covering identity, snapshot ordering and recovery, reconnect, and authoritative carry. [Atlas](../tests/test_atlas_join_by_ip_ui.gd) passed 23 checks. Desktop and simulated landscape-touch route checks passed with a 120 FPS cap.
- Two Windows game processes entered through Title and the First Steps postcard. The host entered with no guest. The guest collected pebbles, assigned a shortcut, discovered the traveller and took wood from the host's Fern bin. The host built the bench. Both saw the resting stage, and the guest retained 4 XP while the host reached 34 XP. Reconnecting restored the guest's private inventory, shortcut and XP along with the shared stage. The host continued solo and reopened the same save with the resting stage and 34 XP. Both processes reported zero assertion failures. Headless exit reported generic ObjectDB warnings.
- Windows and the physical Galaxy Tab S11 Ultra (SM-X936B, 2960×1848, Vulkan Forward Mobile on Android) passed in both host directions on the same LAN. The signed Android probe used `com.strawberryhollow.chibi.s11lanprobe` with a separate test profile. Each guest saw the other avatar and collected pebbles through actual ENet while the host retained private inventory. USB ADB was online for the checks. Logs are in `C:/Users/count/Documents/Chibi-review-20261202-delivery/checkpoint-6/`.
- Production Windows x86_64 and Android ARM64 Forward Mobile builds exported with Godot 4.7.2. The Windows package reached the real Title and exited with code 0 in a hidden headless smoke test. The production Android package `com.strawberryhollow.chibi` verified with APK signatures v2 and v3 and declared `android.permission.INTERNET`. The live tablet run used the isolated probe so the tablet's installed regular package and save were preserved. The export logs, signature, permission and SHA-256 manifest are in the checkpoint 6 evidence directory.
- Pending physical checks cover the Fold5 in both host roles and launching with no active LAN interface before restoring connectivity in the same host session. The wildcard socket is designed to accept traffic on interfaces as they become available. The two-game test establishes that a host can play without a connected guest.
