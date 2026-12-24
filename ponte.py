# Il ponte: gira sulla VPS solo in memoria, finche' "Accendi il ponte e gioca.bat" e' aperto. Passa pacchetti tra due PC.
import asyncio, hmac, os, sys, threading, time
CHIAVE, PORTA = b'@CHIAVE@', @PORTA@
if os.getuid() == 0:                    # niente permessi da amministratore
    os.setgroups([]); os.setgid(65534); os.setuid(65534)
os.nice(5)
dentro, vivo = {}, time.time()

def battito():                          # chiuso il .bat, l'ingresso finisce e il ponte con lui
    global vivo
    while sys.stdin.buffer.readline(): vivo = time.time()
    os._exit(0)

async def cliente(r, w):
    io = None
    try:
        h = await asyncio.wait_for(r.readexactly(33), 10)
        if not hmac.compare_digest(h[:32], CHIAVE) or h[32:] not in (b'A', b'B'): return
        io, altro = h[32:], b'B' if h[32:] == b'A' else b'A'
        if io in dentro: dentro[io].close()
        dentro[io] = w
        while True:
            t = await asyncio.wait_for(r.readexactly(2), 30)
            d = await r.readexactly(int.from_bytes(t, 'big'))
            o = dentro.get(altro)
            if o and o.transport.get_write_buffer_size() < 65536: o.write(t + d)   # linea piena: si perde, come UDP
    except (OSError, EOFError, asyncio.TimeoutError): pass
    finally:
        if dentro.get(io) is w: del dentro[io]
        w.close()

async def tutto():
    await asyncio.start_server(cliente, '0.0.0.0', PORTA)
    print('pronto', flush=True)
    while time.time() - vivo < 60: await asyncio.sleep(5)   # PC spento di colpo: si chiude da solo

threading.Thread(target=battito, daemon=True).start()
asyncio.run(tutto())
os._exit(0)
