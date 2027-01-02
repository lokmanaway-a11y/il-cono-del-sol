from pathlib import Path
import zlib,struct,gzip,json,base64,hashlib
v=json.loads(base64.b64decode(json.loads(Path('stable.json').read_bytes())['Body']))
assert v['Sequence']==47
p46=next(e['File'] for e in v['Deltas'].values() if e['Version']=='0.3.46')
assert hashlib.sha256(Path('package/patch-46-47.gz').read_bytes()).hexdigest()==p46['Hash']
p45=next(e['File'] for e in v['Deltas'].values() if e['Version']=='0.3.45')
assert hashlib.sha256(Path('package/patch-45-47.gz').read_bytes()).hexdigest()==p45['Hash']
p44=next(e['File'] for e in v['Deltas'].values() if e['Version']=='0.3.44')
assert hashlib.sha256(Path('package/patch-44-47.gz').read_bytes()).hexdigest()==p44['Hash']
old=gzip.decompress(Path('game-43.gz').read_bytes())[8:]
entry=v['Deltas'][hashlib.sha256(old).hexdigest()]['File']
patch=Path('package/patch-43-47.gz').read_bytes()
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
Path('game-47.gz').write_bytes(full)
