"""Lance un duel via un proxy TLS local avec certificat temporaire."""
import asyncio
import os
from pathlib import Path
import ssl
import subprocess
import tempfile


async def pipe(reader, writer):
    try:
        while data := await reader.read(65536):
            writer.write(data)
            await writer.drain()
    finally:
        writer.close()


async def proxy(reader, writer):
    up, down = await asyncio.open_connection("127.0.0.1", 35876)
    await asyncio.gather(pipe(reader, down), pipe(up, writer))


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
        async with await asyncio.start_server(proxy, "localhost", 35878, ssl=tls):
            proc = await asyncio.create_subprocess_exec(
                "bash", "tests/match.sh",
                env=dict(os.environ, ICS_WS="https://localhost:35878", ICS_TEST_CA=str(cert)))
            return await proc.wait()


if __name__ == "__main__":
    raise SystemExit(asyncio.run(duel()))
