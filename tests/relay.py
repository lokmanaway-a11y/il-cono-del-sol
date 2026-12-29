"""Simule un tunnel UDP mono-client vers le serveur local du test match.sh."""
import os
import select
import socket
import subprocess
import sys

ip = sys.argv[1]
with socket.socket(type=socket.SOCK_DGRAM) as front, socket.socket(type=socket.SOCK_DGRAM) as back:
    front.bind((ip, 35877))
    back.connect(("127.0.0.1", 35876))
    with subprocess.Popen(["bash", "tests/match.sh"], env=dict(os.environ, ICS_RELAY=ip)) as test:
        while test.poll() is None:
            for sock in select.select([front, back], [], [], 0.1)[0]:
                if sock is front:
                    data, sender = front.recvfrom(65535)
                    if sender[0] == ip:
                        client = sender
                        back.send(data)
                else:
                    try:
                        front.sendto(back.recv(65535), client)
                    except ConnectionRefusedError:
                        pass
        sys.exit(test.returncode)
