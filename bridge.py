# The bridge: runs on the server in memory only, while "Start bridge and play.bat" is open. Passes packets between two PCs.
import asyncio, hmac, os, sys, threading, time
KEY, PORT = b'@KEY@', @PORT@
if os.getuid() == 0:                    # no administrator rights
    os.setgroups([]); os.setgid(65534); os.setuid(65534)
os.nice(5)
inside, alive = {}, time.time()

def heartbeat():                          # once the .bat closes, the input ends and so does the bridge
    global alive
    while sys.stdin.buffer.readline(): alive = time.time()
    os._exit(0)

async def client(r, w):
    me = None
    try:
        h = await asyncio.wait_for(r.readexactly(33), 10)
        if not hmac.compare_digest(h[:32], KEY) or h[32:] not in (b'A', b'B'): return
        me, other = h[32:], b'B' if h[32:] == b'A' else b'A'
        if me in inside: inside[me].close()
        inside[me] = w
        while True:
            t = await asyncio.wait_for(r.readexactly(2), 30)
            d = await r.readexactly(int.from_bytes(t, 'big'))
            o = inside.get(other)
            if o and o.transport.get_write_buffer_size() < 65536: o.write(t + d)   # line full: the packet is lost, like UDP
    except (OSError, EOFError, asyncio.TimeoutError): pass
    finally:
        if inside.get(me) is w: del inside[me]
        w.close()

async def main():
    await asyncio.start_server(client, '0.0.0.0', PORT)
    print('ready', flush=True)
    while time.time() - alive < 60: await asyncio.sleep(5)   # PC switched off abruptly: it closes by itself

threading.Thread(target=heartbeat, daemon=True).start()
asyncio.run(main())
os._exit(0)
