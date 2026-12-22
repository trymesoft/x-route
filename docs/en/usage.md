# Using XRoute

**English** · [简体中文](../zh-CN/usage.md) · [Home](../../README.md)

## Route internal destinations

1. In **Settings**, choose one interface for internet traffic (WAN) and one for internal destinations (LAN). Select the disconnect policy and click **Save Settings**.
2. In **Rules**, add a CIDR subnet, IPv4 address or full domain. Replace examples such as `192.0.2.0/24`, `198.51.100.42` and `docs.example.org` with your own targets. Stop routing before editing.
3. In **Overview**, click **Start Routing**, review the gateways and rules, then authorize the helper. Solid lines indicate active paths. During fallback only the LAN path lights up.
4. Enter a destination in **Route Check**. Compare current and expected interfaces for each IPv4 address. A matching route cannot guarantee access to a port, service or TLS endpoint.

XRoute saves rules in `~/Library/Application Support/XRoute/config.json`. Closing the window keeps the session active. Stop routing or quit from the menu bar to remove temporary settings.

## Choose interfaces

Use two different interfaces with non-overlapping directly connected subnets. Wi-Fi, Ethernet and USB tethering are supported when macOS exposes them as distinct network services. Two hotspots on one Wi-Fi device count as one interface.

Automatic selection prefers Wi-Fi for WAN and Ethernet for LAN. A manual choice takes priority. The other side avoids that device and can use a different ready interface if the preferred type is unavailable. Ties follow the network service order. You can also reverse the roles or choose two interfaces of the same type.

Interfaces stay fixed throughout a session. If an automatic WAN is missing, the helper can start on LAN and bind an eligible WAN once it becomes available. Unplugging a manually selected device never binds a different one automatically.

When upgrading from 1.2 or earlier, the default `en0 / en7` pair, missing interfaces and mismatched interface types switch to automatic selection. Select and save that pair again if you intended to pin it. Rules and LAN DNS are preserved.

## Disconnect policies

- **Switch to LAN** is the default. Both temporary routes move to LAN until WAN returns. Internet access requires a working upstream connection on LAN. Custom LAN DNS takes priority over DNS supplied by the interface. Recovery requires no further authorization.
- **Stop routing and restore system routes** requires both interfaces at startup. After a disconnect, restart routing manually.
- Losing LAN stops routing under either policy. A WAN disconnect includes loss of a usable IPv4 address, gateway or IPv4 DNS. XRoute does not probe upstream connectivity or individual sites. Existing connections may need to reconnect.

## Routing, DNS and proxies

XRoute reads network state from SystemConfiguration. Temporary routes for `0.0.0.0/1` and `128.0.0.0/1` use WAN. Internal subnets and addresses resolved for LAN domains use LAN. The system default route stays intact. Directly connected networks and more specific routes take precedence. Check a specific destination with `route -n get 1.1.1.1`.

Add each full domain separately. The helper refreshes A records through LAN DNS every 60 seconds. Subdomains use the same DNS but need their own routing rules. Sites sharing an IP share the route. Set a manual LAN DNS IPv4 address only if needed.

The helper merges LAN exceptions into system proxies pointing to 127.0.0.1 on the selected interfaces at startup and during failover. It removes only entries added by the session. In-app proxies, encrypted DNS, VPNs and IPv6 can follow different paths. Failed lookups, failed route checks or a VPN taking over the default interface stop the session and trigger a rollback attempt.

If the helper is forcibly terminated, you may need to restart your Mac to clear temporary routes and restore proxy exceptions manually. To uninstall, quit normally and move XRoute to the Trash. Keep the configuration file if you plan to reinstall.

## Language and appearance

In **Settings → Language**, choose **Follow System**, **English** or **简体中文**. The default uses Simplified Chinese when the preferred language is Chinese, otherwise English. The app saves changes immediately, even during routing. System dialogs follow macOS. The helper keeps the language from the start of its session.

Choose **System**, **Light** or **Dark** under **Theme**. Changes affect the window, panel and dialogs immediately without changing macOS appearance.

## Menu bar

Click the crossed lines to see status, interface addresses and the number of enabled rules. Parallel lines indicate LAN only. The menu bar switch uses saved rules directly. Use the main window to review a preview first. Command-drag the icon to reposition it.

Press Esc or click outside to dismiss the panel. Closing the main window with ⌘W hides the Dock icon and removes XRoute from ⌘Tab. Reopening restores it. Minimizing with ⌘M keeps it visible. Press ⌘Q to quit and stop routing. **Launch at Login** starts the menu bar app only. Routing still needs authorization.

## Traffic and hidden features

Option-click the icon for per-interface rates, gateways, DNS and session totals. Rates use interface counters and need two samples after launch or reconnection. Totals include other apps and IPv6. Fallback and recovery each count as one switch. Statistics stay in memory and reset when routing stops.

- Open **Route Universe** from the expanded panel or click the app icon five times. Blue represents WAN and green represents LAN. Incoming particles travel toward your Mac and outgoing particles move away. Press Esc to return.
- Scroll over the planet or use the arrows to switch worlds. Double-click the star to summon Space Cat. Reduce Motion keeps the map and menu icon still while rates continue updating.
- Double-click XRoute in the sidebar and feed the cat three fish. Open **Help** and click the paw to view your collection. Collect four prints to unlock a title.
- Click the version seven times to unlock Matrix and Neon. Try localhost, 127.0.0.1, 1.1.1.1 or 8.8.8.8 in Route Check. The localhost shortcut reads the local loopback route without a DNS request. Loopback addresses cannot be added as rules.
