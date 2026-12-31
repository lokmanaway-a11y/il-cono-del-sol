"""Generate signed Kasumi releases from exported Godot 4 packs, outside the game tree."""
import argparse, base64, gzip, hashlib, json, os, struct
from pathlib import Path
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

def digest(data):
    return hashlib.sha256(data).hexdigest()

def resources(data):
    # Godot 4.7, unencrypted, directory at end, relative data offsets.
    if struct.unpack_from('<4sI', data) != (b'GDPC', 4) or struct.unpack_from('<I',data,20)[0] != 2:
        raise ValueError('unsupported PCK')
    base, directory = struct.unpack_from('<QQ',data,24)
    pos = directory + 4
    entries = []
    for _ in range(struct.unpack_from('<I',data,directory)[0]):
        pos += 4 + struct.unpack_from('<I',data,pos)[0]
        offset, size = struct.unpack_from('<QQ',data,pos)
        pos += 36
        start = base + offset
        if start+size > directory:
            raise ValueError('invalid PCK offset')
        if size:
            entries.append((start, size, digest(data[start:start+size])))
    return sorted(entries)

def patch(old, new):
    # COPY = (source offset, length). For literal bytes offset is UINT32_MAX.
    src = {sha:(p,n) for p,n,sha in resources(old)} if old else {}
    output = bytearray()
    last = 0
    def literal(end):
        if last < end:
            output.extend(struct.pack('<II', 0xffffffff, end-last))
            output.extend(new[last:end])
    if src:
        for p,n,sha in resources(new):
            if sha not in src or p < last or n < 16:
                continue
            literal(p)
            output.extend(struct.pack('<II', src[sha][0], n))
            last = p+n
    literal(len(new))
    return gzip.compress(bytes(output), compresslevel=6, mtime=0)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--key', required=True,type=Path)
    parser.add_argument('--init', action='store_true')
    parser.add_argument('--out', required=True,type=Path)
    parser.add_argument('--builds', required=True,type=Path)
    parser.add_argument('--number',required=True,type=int)
    args = parser.parse_args()
    pub=Path(__file__).with_name('public.hex')
    if args.init:
        if pub.exists():raise SystemExit('public key already pinned')
        args.key.parent.mkdir(mode=0o700,parents=True,exist_ok=True)
        key=Ed25519PrivateKey.generate()
        with os.fdopen(os.open(args.key,os.O_CREAT|os.O_EXCL|os.O_WRONLY,0o600),'wb') as f:
            f.write(key.private_bytes_raw())
        pub.write_text(key.public_key().public_bytes_raw().hex()+'\n')
    key=Ed25519PrivateKey.from_private_bytes(args.key.read_bytes())
    if key.public_key().public_bytes_raw().hex()!=pub.read_text().strip():raise SystemExit('wrong key')
    args.out.mkdir(parents=True,exist_ok=True)
    def data(i):
        base=args.builds/f'v03{i}'
        raw=(base/'linux/Il-Cono-del-Sol.pck').read_bytes()
        if (base/'windows/Il Cono del Sol.pck').read_bytes()!=raw:raise ValueError('platform mismatch')
        return raw
    number=args.number
    new=data(number)
    out=dict(Sequence=number, Version=f'0.3.{number}', Target=digest(new), Size=len(new), Deltas={})
    def add(name,old):
        buf=patch(old,new)
        (args.out/name).write_bytes(buf)
        print(name,len(buf))
        return dict(Name=name,Size=len(buf),Hash=digest(buf))
    out['Full']=add(f'game-{number}.gz',None)
    for i in range(20,number):
        old=data(i)
        if old==new:raise ValueError('version reused')
        out['Deltas'][digest(old)]=dict(Version=f'0.3.{i}',File=add(f'patch-{i}-{number}.gz',old))
    body=json.dumps(out,separators=(',',':'),sort_keys=True).encode()
    encode=lambda data:base64.b64encode(data).decode()
    (args.out/'stable.json').write_text(json.dumps(dict(Body=encode(body),Signature=encode(key.sign(body))))+'\n')

if __name__=='__main__': main()
