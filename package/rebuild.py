"""Reconstitue les correctifs à partir des octets du jeu et de leurs commandes COPY.
Chaque résultat doit être identique au téléchargement décrit par le manifeste signé.
"""
import base64
import gzip
import hashlib
import json
import struct
import zlib
from pathlib import Path


def checked(blob, entry):
    if len(blob) != entry['Size'] or hashlib.sha256(blob).hexdigest() != entry['Hash']:
        raise ValueError('Correctif différent du manifeste ' + entry['Name'])


def restore(data, template):
    header, commands, footer = template
    p = 0
    payload = bytearray()
    for origin, count in commands:
        payload.extend(struct.pack('<II', origin, count))
        if origin == 0xffffffff:
            payload.extend(data[p:p + count])
        p += count
    if p != len(data):
        raise ValueError('Taille de la reconstruction invalide')
    stream = zlib.compressobj(6, zlib.DEFLATED, -15)
    return bytes.fromhex(header) + stream.compress(payload) + stream.flush() + bytes.fromhex(footer)


def main():
    directory = Path(__file__).parent
    signed = json.loads((directory / 'stable.json').read_bytes())
    version = json.loads(base64.b64decode(signed['Body']))
    full = version['Full']
    content = (directory / full['Name']).read_bytes()
    checked(content, full)
    game = gzip.decompress(content)[8:]
    if hashlib.sha256(game).hexdigest() != version['Target']:
        raise ValueError('Jeu inattendu')
    recipes = json.loads((directory / 'deltas.json').read_bytes())
    for delta in version['Deltas'].values():
        entry = delta['File']
        name = entry['Name']
        if name != Path(name).name or not name.endswith('.gz'):
            raise ValueError('Nom de correctif inconnu')
        result = restore(game, recipes[name])
        checked(result, entry)
        (directory / name).write_bytes(result)
        print(name, len(result))


if __name__ == '__main__':
    main()
