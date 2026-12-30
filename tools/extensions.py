"""Installe les bibliothèques Godot x86-64 de Kasumi depuis les archives officielles."""
import hashlib
import io
import sys
import urllib.request
from pathlib import Path
from zipfile import ZipFile

PACKAGES = {
    'webrtc_native': ('godotengine/webrtc-native/releases/download/1.2.2-stable/godot-extension-webrtc_native.zip',
                      '98e9446921740d995bd9ca1be48798dc3c2ceed51e044a25ce18b3cff11f56e5'),
    'Terrain3D': ('TokisanGames/Terrain3D/releases/download/v1.1.0-stable/Terrain3D_v1.1.0-stable.zip',
                  '51b78bc758f5759cbc8eaaab14e5cf4e8661717e265fdd760f5abf945f15b243'),
    'godot_voxel': ('Zylann/godot_voxel/releases/download/v1.7x/GodotVoxelExtension.zip',
                    '600737572a5e25541ba6f503e842a3717ba19afafa5474510a6ceff995a1d2d8'),
    'EffekseerForGodot4': ('effekseer/EffekseerForGodot4/releases/download/1.80.7/EffekseerForGodot4-180_7.zip',
                           '581e02b4ad773df39674c6c5d57bc6c132adf6fe38ae60a75bf230f251d56fef'),
}
root = Path(__file__).resolve().parents[1]
for package, (url, digest) in PACKAGES.items():
    data = ((Path(sys.argv[1]) / (package+'.zip')).read_bytes() if len(sys.argv)>1
            else urllib.request.urlopen('https://github.com/'+url, timeout=180).read())
    if hashlib.sha256(data).hexdigest() != digest:
        raise SystemExit('Empreinte invalide pour '+package)
    with ZipFile(io.BytesIO(data)) as archive:
        for item in archive.namelist():
            if item.endswith('/'):
                continue
            path = item[item.index('addons/'):] if 'addons/' in item else ''
            if package=='EffekseerForGodot4' and item.endswith('/LICENSE'):
                path='addons/effekseer/LICENSE.txt'
            if not path or '..' in Path(path).parts:
                continue
            library = '/bin/' in path or (package == 'webrtc_native' and '/lib/' in path)
            if library and not (path.endswith(('.dll','.so')) and 'x86_64' in path and ('linux' in path or 'windows' in path)):
                continue
            if not library and not (path.endswith(('EffekseerSound.gd','.gdextension','.gdextension.uid','.svg','.png')) or 'license' in path.lower()):
                continue
            dest = root / path
            dest.parent.mkdir(parents=True,exist_ok=True)
            dest.write_bytes(archive.read(item))
    print(package, 'installé')
