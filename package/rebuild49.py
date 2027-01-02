from pathlib import Path
import zlib,struct,gzip,json,base64,hashlib
v=json.loads(base64.b64decode(json.loads(Path('stable.json').read_bytes())['Body']))
assert v['Sequence']==49
old=gzip.decompress(Path('game-48.gz').read_bytes())[8:]
entry=v['Deltas'][hashlib.sha256(old).hexdigest()]['File']
patch=Path('package/patch-48-49.gz').read_bytes()
assert hashlib.sha256(patch).hexdigest()==entry['Hash']
d=gzip.decompress(patch)
z=bytearray()
pos=0
while pos<len(d):
    off,n=struct.unpack_from('<II',d,pos)
    pos+=8
    if off==0xffffffff:
        z.extend(d[pos:pos+n])
        pos+=n
    else:
        z.extend(old[off:off+n])
assert hashlib.sha256(z).hexdigest()==v['Target']
raw=struct.pack('<II',0xffffffff,len(z))+z
full=zlib.compress(raw,6,31)
assert hashlib.sha256(full).hexdigest()==v['Full']['Hash']
Path('game-49.gz').write_bytes(full)
