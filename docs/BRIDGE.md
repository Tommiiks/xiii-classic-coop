# The bridge

The game can only connect to an IP address. The bridge (*ponte* in the scripts) lets two people play over the internet without exchanging addresses or opening router ports. It needs a small Linux server that one of the two players controls.

## How it connects

1. Each game talks to `127.0.0.1:7790`, where the bridge runs on the same PC. The installer fills in that address.
2. The two bridges find each other through your server.
3. They try a direct link between the two homes. Public STUN servers (Google and Cloudflare) tell each side its own public address.
4. If the routers do not allow a direct link, traffic goes through your server, with more delay.

The window tells you which one you have: `linea diretta` means direct, `si passa dalla VPS` means through the server.

The server part is one short Python script sent over SSH. It runs in memory, writes nothing to disk, gives up administrator rights if it has them, and stops when the window that started it closes.

## Set it up

**On the server:** Python 3, plus one TCP port reachable from outside.

**On the PC of the player who owns the server:** `ssh <server>` has to work without asking for a password, and the server must already be in `known_hosts`. Connect once by hand to check.

1. Copy `ponte.example.txt` to `ponte.txt`.
2. Put three values on its only line, separated by spaces: the server's IPv4 address, the TCP port, and a key of **exactly 32** letters and digits. This PowerShell line makes a key:

   ```powershell
   [guid]::NewGuid().ToString('N')
   ```
3. Give the same `ponte.txt` to your friend privately. They put it in the main folder, next to `Coop.u`.

**To play:**
- The server's owner opens `Accendi il ponte e gioca.bat` and leaves it open.
- The other player opens `Windows\Gioca in due.bat` and leaves it open.

Either of you can host the game.

## Security

- `ponte.txt` lets anyone into your bridge. Do not publish it. It is in `.gitignore`.
- The SSH key stays on its owner's PC. Never send it to your friend: they do not need it.
- Traffic is **not encrypted**, and the key is sent in clear text. It keeps strangers out of a game session. It is not a VPN.
