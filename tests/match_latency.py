"""Deux processus de jeu sur la boucle locale avec 72 ms par trajet et gigue.
Python 3.11+, Bash et Godot dans le PATH. Depuis la racine du projet.
"""
import os
import asyncio
import itertools

JITTER = (0, 6, -5, 2, 12, -2, 4, -3, 43, -5, 7, 0)


async def forward(reader, writer):
    queue = asyncio.Queue()
    loop = asyncio.get_running_loop()

    async def read():
        for jitter in itertools.cycle(JITTER):
            chunk = await reader.read(65536)
            if not chunk:
                await queue.put((None, b''))
                return
            await queue.put((loop.time() + (72 + jitter) / 1000, chunk))

    async def write():
        while True:
            when, chunk = await queue.get()
            if when is None:
                if writer.can_write_eof():
                    writer.write_eof()
                return
            await asyncio.sleep(max(0, when - loop.time()))
            writer.write(chunk)
            await writer.drain()

    async with asyncio.TaskGroup() as group:
        group.create_task(read())
        group.create_task(write())


async def accept(client_reader, client_writer):
    server_writer = None
    try:
        server_reader, server_writer = await asyncio.open_connection('127.0.0.1', 7777)
        async with asyncio.TaskGroup() as group:
            group.create_task(forward(client_reader, server_writer))
            group.create_task(forward(server_reader, client_writer))
    except* OSError:
        pass
    finally:
        client_writer.close()
        if server_writer:
            server_writer.close()


async def main():
    server = await asyncio.start_server(accept, '127.0.0.2', 7777)
    async with server:
        for action in ("ICS_BARRAGE", "CONO_DUEL"):
            env = dict(os.environ, ICS_WS="127.0.0.2", ICS_SAME_SKIN="1")
            env[action] = "1"
            print("Test", action, flush=True)
            test = await asyncio.create_subprocess_exec("bash", "tests/match.sh", env=env)
            if await test.wait():
                raise SystemExit(1)


asyncio.run(main())
