# LAN skirmish with two humans and optional bots

Use the same game build on two PCs on a trusted local network. Each player picks a country. The host picks the map, spawn positions, starting credits, starting units, victory condition, supply crates and HQ repacking.

1. Open **Multiplayer** from the main menu. On the host PC, use **Teams and rules** to adjust the match in Skirmish and return to Multiplayer. The host and guest take seats 1 and 2. Extra seats run on the host. Give the first two seats the same team letter for co-op and set at least one other seat to an opposing team.
2. Choose your country with the arrows. On the host, click the IP button to cycle through network adapters, then choose **Host on this address**. Use the address for the Wi-Fi or Ethernet network shared by both PCs. The address `127.0.0.1` only works for two instances on the same computer.
3. On the guest PC, choose your country and click **Search**, then select a nearby game. You can also type the host's IPv4 address and press **Connect**.
4. Check the countries and rules in the lobby. The host chooses **Start Match**. Use **Disconnect** to leave the lobby before starting.

LAN uses the bundled balance settings for both players. Your local balance profile is restored when you return to the main menu. The game runs at normal speed. Opening a menu leaves the battle running for both players. Leaving a live match or losing the connection ends the match. There is no reconnect. Start another lobby to play again.

## Connection details

The host listens for game traffic on TCP port 37871 on the chosen IPv4 address. Search uses UDP port 37872. If broadcast discovery is unavailable, use direct connect. Check that both machines can communicate on the same local network. Some guest Wi-Fi networks isolate clients. The protocol has no authentication or encryption. Keep it on a trusted LAN.

## Implementation and checks

The lobby and local discovery follow the Cinder League approach. World on Edge runs one authoritative simulation on the host at 20 ticks per second. The guest sends orders with stable entity IDs. The host validates ownership and legality, then sends compressed snapshots of the guest's view and order acknowledgements. Both interfaces treat their own side as player zero. The guest sees explored ground and radar contacts under the same rules as the host.

From the project root, run `godot --headless --script tests/lan.gd` with the two ports available. The test starts two local peers, checks discovery and direct join, exercises orders and visibility, and verifies surrender and disconnect handling, including mixed human and AI play. Testing two physical PCs also covers local firewall and router behaviour.
