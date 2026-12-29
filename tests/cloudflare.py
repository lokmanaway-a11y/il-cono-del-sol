"""Essai Web complet sur localhost avec un relais HTTPS/WSS de test."""
import asyncio
import os
from pathlib import Path
import ssl
import subprocess
import sys
import tempfile
from playwright.async_api import async_playwright
from tls import pipe


async def proxy(reader, writer):
    up, down = await asyncio.open_connection("127.0.0.1", 35880)
    await asyncio.gather(pipe(reader, down), pipe(up, writer), return_exceptions=True)


async def guest(root):
    async with async_playwright() as pw:
        browser = await pw.chromium.launch(executable_path=os.getenv("CHROMIUM", "/usr/bin/chromium"),
            args=["--enable-unsafe-swiftshader", "--use-angle=swiftshader", "--disable-dev-shm-usage"])
        # Uniquement pour le certificat temporaire de localhost.
        page = await browser.new_page(viewport={"width":960,"height":540},ignore_https_errors=True)
        page.on("pageerror", lambda exc: print("Erreur page",exc))
        page.on("console",lambda msg: print(msg.text[:240]) if msg.type=="error" else None)
        page.on("websocket",lambda ws:print("Socket",ws.url,flush=True))
        await page.goto("https://localhost:35878/#salon=KASUMI")
        await page.wait_for_function('!document.querySelector("#status")', timeout=65000)
        await page.wait_for_timeout(3500)
        await page.screenshot(path=root/"salon.png")
        await page.mouse.click(724,193)
        await page.wait_for_timeout(1700)
        await page.screenshot(path=root/"selection.png")
        await page.mouse.click(750,483)
        await page.wait_for_function("window.kasumi.playing", timeout=60000)
        await page.wait_for_timeout(1800)
        await page.mouse.click(466,267)
        await page.wait_for_function("!!document.pointerLockElement", timeout=30000)
        await page.keyboard.down("w")
        await page.keyboard.press("1",delay=220)
        await page.wait_for_timeout(1500)
        await page.keyboard.up("w")
        await page.screenshot(path=root/"partie.png",timeout=60000)
        await browser.close()


async def run():
    root=Path(tempfile.mkdtemp())
    print(root,flush=True)
    cert=root/"cert.pem"
    key=root/"key.pem"
    subprocess.run(["openssl","req","-x509","-nodes","-newkey","rsa:2048","-subj","/CN=localhost",
                    "-addext","subjectAltName=DNS:localhost","-days","1","-keyout",key,"-out",cert],
                   check=True,stderr=subprocess.DEVNULL)
    tls=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    tls.load_cert_chain(cert,key)
    with (root/"host.log").open("w") as log:
        game=subprocess.Popen(["godot","--headless","--max-fps","75","--script","tests/web_host.gd"],
                              stdout=log,stderr=log,env=dict(os.environ,XDG_DATA_HOME=str(root)))
        portal=subprocess.Popen([sys.argv[1],"35876","35880",str(game.pid)])
        try:
            async with await asyncio.start_server(proxy,"localhost",35878,ssl=tls):
                await asyncio.sleep(1)
                await guest(root)
                logs=(root/"host.log").read_text()
                assert "BROWSER IN LOBBY" in logs and "GAME STARTED" in logs
                assert "SPELL OK" in logs and "MOVE OK" in logs,logs[-1000:]
                print("Salon + sélection + combat + mouvement + sort OK")
        finally:
            for proc in (portal,game):
                proc.terminate()
                proc.wait()


if __name__=="__main__":
    asyncio.run(run())
