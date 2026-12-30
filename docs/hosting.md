# Hosting a match over the internet

One person hosts and the other joins their address. Only the host has to set anything up. The game uses
**UDP port 7777**.

## Same house or same network

No router setup needed. The host chooses **Host a match**, and the waiting screen shows the address to type in, such as
`192.168.1.20`. If Windows asks about the firewall, allow Godot on private networks.

## Over the internet

Your router blocks connections it did not ask for. Port forwarding tells it to send UDP port 7777 to your computer.

1. **Find your computer's local address.** Choose **Host a match** and read it from the waiting screen, or run `ipconfig`
   and look for "IPv4 Address". If there are several, use the one on the adapter that also lists a "Default Gateway".
2. **Open your router's page.** Type the "Default Gateway" address from `ipconfig` into a browser and sign in. The
   login is often printed on the router.
3. **Keep the local address from changing.** Look for "DHCP reservation" or "static lease" and reserve it for your computer.
   Without this, forwarding can stop working after a restart.
4. **Add the forwarding rule.** It may be under "Port forwarding", "Virtual server" or "NAT":
   - Protocol: **UDP** (not TCP)
   - External and internal port: **7777**
   - Internal address: the one from step 1
5. **Let it through the Windows firewall.** Windows asks the first time you host. If you missed it, open "Allow an app
   through Windows Firewall" and tick the Godot program you run the game with, for the type of network you are on.
6. **Find your internet address.** The router's status page shows it as "WAN" or "Internet" address. Send that to your
   opponent. It can change from day to day.
7. **Test it with someone outside your network.** Joining your own internet address from inside often fails even
   when everything is right.

Your internet address shows roughly where you are, so only give it to people you trust. Remove the rule when you stop hosting.

To use another port, start the game with `--port=N` and forward that one. Your opponent joins `ADDRESS:N`.

## When it cannot work

Some providers share one internet address between many customers (CGNAT), and then forwarding on your router does nothing.
Compare the WAN address on your router's page with what a "what is my IP" website shows. If they differ, or the WAN
address starts with `10.`, `192.168.`, `172.16.` to `172.31.`, or `100.64.` to `100.127.`, something else is sharing it.

- If you have two routers, forward the port on both, or put one in bridge mode.
- Let the other person host.
- Ask your provider for a public IPv4 address. Some charge for it.
- Use a VPN made for private networks, such as Tailscale or ZeroTier, on both computers, and join the address it gives the host.

Steam, planned for after version 1, will make all of this unnecessary.

## If they cannot join

| Message | Likely cause |
|---|---|
| Could not reach the host | Wrong address, firewall, or the port is not forwarded as UDP |
| The host is busy with someone else, or stopped hosting | The host is already playing |
| You and the host have different match settings | One of you has a different version of the game |
| Could not open UDP port 7777 | Another copy of the game is already hosting on this computer |
