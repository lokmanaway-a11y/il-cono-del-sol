"""Ne publie ni l'invitation ni les identifiants du tunnel dans les journaux."""
import subprocess, os, re, sys, tempfile, time
from pathlib import Path
with tempfile.TemporaryDirectory() as tmp:
    path=Path(tmp)
    os.environ.update(ICS_TEST_INVITATION=str(path/"link"),XDG_DATA_HOME=str(path/"data"))
    cmd=["godot","--headless","--max-fps","30","--script","tests/cloudflare_direct.gd","--"]
    def start(role):
        return subprocess.Popen(cmd+[role],stdout=(path/role).open("w"),stderr=subprocess.STDOUT)
    start_time=time.monotonic()
    host=start("host")
    client=None
    ok=False
    seen=set()
    try:
        while time.monotonic()-start_time < 95:
            for log in path.glob('data/**/tunnel.log'):
                journal=log.read_text(errors='replace')
                for milestone in ['Requesting new quick Tunnel','trycloudflare.com','Registered tunnel connection','Failed to dial','Failed to serve','protocol=quic','protocol=http2']:
                    if milestone in journal and milestone not in seen:
                        seen.add(milestone)
                        print('%.1f s'% (time.monotonic()-start_time),milestone, flush=True)
            if not client and (path/"link").exists() and (path/"link").stat().st_size>0:
                print('%.1f s : invitation disponible'%(time.monotonic()-start_time),flush=True)
                client=start('guest')
            if host.poll()!=None:
                if client: client.wait(timeout=23)
                break
            time.sleep(.2)
        for role in ["host","guest"]:
            if not (path/role).exists():continue
            log=(path/role).read_text(errors='replace')
            for line in log.splitlines():
                if any(key in line for key in ['ERROR','INVITATION','DNS et','Godot Engine','Cloudflare','tunnel','Erreur','refus','inaccessible','interrompue','délai']) and ' INF ' not in line and ' ERR ' not in line:
                    print(role, re.sub(r'[\w.-]+\.trycloudflare\.com','(adresse masquée)',line[:230]))
        ok = client and client.poll()==0 and host.poll()==0 and all('INVITATION WSS OK' in (path/r).read_text() for r in ['host','guest'])
    finally:
        for p in (client,host):
            if p and p.poll()==None:p.terminate()
    sys.exit(0 if ok else 1)
