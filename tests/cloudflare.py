"""Client officiel cloudflared vers un relais WSS local de test (websockets 16)."""
import asyncio
import os
from pathlib import Path
import ssl
import subprocess
import sys
import tempfile
from websockets.asyncio.server import serve


async def proxy(ws):
    reader, writer = await asyncio.open_connection("127.0.0.1", 35876)

    async def upload():
        async for message in ws:
            writer.write(message)
            await writer.drain()

    async def download():
        while data := await reader.read(32768):
            await ws.send(data)

    tasks = [asyncio.create_task(fn()) for fn in (upload, download)]
    try:
        await asyncio.wait(tasks, return_when=asyncio.FIRST_COMPLETED)
    finally:
        for task in tasks:
            task.cancel()
        await asyncio.gather(*tasks, return_exceptions=True)
        writer.close()


async def duel():
    with tempfile.TemporaryDirectory() as root:
        cert = Path(root) / "cert.pem"
        key = Path(root) / "key.pem"
        subprocess.run(["openssl", "req", "-x509", "-nodes", "-newkey", "rsa:2048",
                        "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost",
                        "-days", "1", "-keyout", key, "-out", cert], check=True,
                       stderr=subprocess.DEVNULL)
        tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        tls.load_cert_chain(cert, key)
        attempts = 0

        def reject_once(conn, request):
            nonlocal attempts
            attempts += 1
            if attempts == 1:
                return conn.respond(503, "Indisponible")

        async with serve(proxy, "localhost", 35878, ssl=tls, process_request=reject_once):
            proc = await asyncio.create_subprocess_exec(
                "bash", "tests/match.sh",
                env=dict(os.environ, ICS_WS="https://test-local.trycloudflare.com",
                         ICS_CF_TEST=str(Path(sys.argv[1]).resolve()), SSL_CERT_FILE=str(cert)))
            status = await proc.wait()
            print("Connexions au proxy", attempts)
            return status or int(attempts < 2)


if __name__ == "__main__":
    raise SystemExit(asyncio.run(duel()))
