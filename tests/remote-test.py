"""Banc CI pour deux machines. Ne partage que la clé publique et l'invitation chiffrée."""
import io
import json
import os
from pathlib import Path
import subprocess as sp
import sys
import time
import zipfile

tmp = Path(os.environ["RUNNER_TEMP"])
repo = os.environ["GITHUB_REPOSITORY"]
run = os.environ["GITHUB_RUN_ID"]
step = sys.argv[1]
env = dict(os.environ, ICS_TEST_INVITATION=str(tmp/"link"), XDG_DATA_HOME=str(tmp/"data"))
env.pop("GH_TOKEN", None)

def get_ip():
    trace = sp.check_output(["curl", "-fsS", "--retry", "2", "https://www.cloudflare.com/cdn-cgi/trace"], text=True)
    return next(s[3:] for s in trace.splitlines() if s.startswith("ip="))

def local(*args):
    sp.check_call(["openssl", *args], cwd=tmp, stderr=sp.DEVNULL)

def fetch(file_name, timeout):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        reply = sp.run(["gh","api",f"repos/{repo}/actions/runs/{run}/artifacts"],capture_output=True)
        if not reply.returncode:
            for a in json.loads(reply.stdout)["artifacts"]:
                if a['name'] != file_name or a['size_in_bytes'] > 5000: continue
                data = sp.check_output(["gh","api",f"repos/{repo}/actions/artifacts/{a['id']}/zip"])
                with zipfile.ZipFile(io.BytesIO(data)) as z:
                    assert z.getinfo(file_name).file_size <= 4096
                    (tmp/file_name).write_bytes(z.read(file_name))
                    return
        time.sleep(8)
    raise RuntimeError("Échange d’invitation expiré")

def launch(role):
    log=(tmp/(role+".log")).open('wb')
    return sp.Popen(["godot","--headless","--max-fps","30","--script","tests/cloudflare_direct.gd","--",role],
                    env=env, stdin=sp.DEVNULL, stdout=log, stderr=log, start_new_session=True)

def check(role):
    return "INVITATION WSS OK" in (tmp/(role+".log")).read_text(errors="ignore")

padding = ["-pkeyopt","rsa_padding_mode:oaep","-pkeyopt","rsa_oaep_md:sha256"]
if step == "key":
    local("genpkey","-algorithm","RSA","-pkeyopt","rsa_keygen_bits:3072","-out","key.pem")
    local("pkey","-in","key.pem","-pubout","-out","guest.pem")
elif step == "host":
    p=launch("host")
    try:
        fetch("guest.pem",130)
        end=time.monotonic()+1470
        while not (tmp/"link").is_file() and time.monotonic()<end:
            if p.poll() is not None: raise RuntimeError("Tunnel indisponible")
            time.sleep(.5)
        url = (tmp/"link").read_text()
        assert url.startswith("https://") and url.endswith(".trycloudflare.com")
        (tmp/"payload").write_text(json.dumps([url, get_ip()]))
        local("pkeyutl","-encrypt","-pubin","-inkey","guest.pem","-in","payload","-out","invitation.bin",*padding)
        print("Lien vérifié, invitation chiffrée pour la machine invitée.")
    except BaseException:
        p.terminate()
        raise
elif step == "guest":
    fetch("invitation.bin",1550)
    local("pkeyutl","-decrypt","-inkey","key.pem","-in","invitation.bin","-out","payload",*padding)
    (tmp/"key.pem").unlink()
    link, ip = json.loads((tmp/"payload").read_text())
    assert ip != get_ip(), "Même sortie Internet"
    print("Deux machines, sorties Internet distinctes vérifiées.")
    (tmp/"link").write_text(link)
    guest = launch("guest")
    assert guest.wait(timeout=45)==0 and check("guest")
    print("INVITATION WSS OK · deuxième machine dans le salon")
elif step == "result":
    for _ in range(120):
        if check("host"):
            print("INVITATION WSS OK · le serveur voit les deux joueurs")
            time.sleep(2)
            break
        time.sleep(1)
    else: raise RuntimeError("Invité absent")
