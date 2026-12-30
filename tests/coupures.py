"""Exécute les essais locaux de coupure et écrit leur journal de preuve."""

import argparse
import contextlib
import datetime
import json
import os
from pathlib import Path
import queue
import shutil
import signal
import socket
import subprocess
import tempfile
import threading
import time


ROOT = Path(__file__).resolve().parents[1]
HOST = ("127.0.0.1", 7777)
PROXY = ("127.0.0.2", 7777)
DISPLAY = ":155"


class Journal:
    def __init__(self, path):
        self.file = path.open("w", encoding="utf-8", buffering=1)
        self.lock = threading.Lock()

    def write(self, line):
        with self.lock:
            print(line, flush=True)
            print(line, file=self.file)


class GameProcess:
    def __init__(self, label, command, env, journal):
        self.label = label
        self.journal = journal
        self.lines = queue.Queue()
        self.process = subprocess.Popen(
            command, cwd=ROOT, env=env, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace",
        )
        journal.write(f"[{label}] PID d’essai {self.process.pid}")
        self.reader = threading.Thread(target=self._read, daemon=True)
        self.reader.start()

    def _read(self):
        with self.process.stdout as stdout:
            for line in stdout:
                line = line.rstrip()
                if line:
                    self.journal.write(f"[{self.label}] {line}")
                    self.lines.put((time.monotonic(), line))
        self.lines.put((time.monotonic(), None))

    def wait_for(self, marker, seconds):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            try:
                observed, line = self.lines.get(timeout=deadline - time.monotonic())
            except queue.Empty:
                break
            if line is None:
                raise AssertionError(f"{self.label} s’est arrêté avant le résultat {marker!r}")
            if line.startswith(marker):
                return observed, line.removeprefix(marker)
        raise AssertionError(f"{self.label} n’a pas donné le résultat {marker!r} dans le délai")

    def kill_for_test(self):
        if self.process.poll() is not None:
            raise AssertionError(f"{self.label} était déjà arrêté")
        began = time.monotonic()
        self.process.send_signal(signal.SIGKILL)
        self.journal.write(f"[essai] SIGKILL envoyé au seul PID {self.process.pid} ({self.label})")
        if self.process.wait(timeout=5) != -signal.SIGKILL:
            raise AssertionError(f"{self.label} ne s’est pas terminé par SIGKILL")
        self.reader.join(timeout=3)
        return began

    def expect_success(self, seconds):
        code = self.process.wait(timeout=seconds)
        self.reader.join(timeout=3)
        if code != 0:
            raise AssertionError(f"{self.label} est sorti avec le code {code}")

    def close(self):
        if self.process.poll() is None:
            self.process.terminate()
            try:
                self.process.wait(timeout=4)
            except subprocess.TimeoutExpired:
                self.process.kill()
                self.process.wait(timeout=4)
        self.reader.join(timeout=3)


class SilenceBridge:
    """Deux sockets locales qui absorbent les données après la mise en silence."""

    def __init__(self):
        self.listener = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.listener.bind(PROXY)
        self.listener.listen(1)
        self.listener.settimeout(0.25)
        self.lock = threading.Lock()
        self.stop = threading.Event()
        self.blocked = False
        self.sockets = ()
        self.threads = []
        self.forwarded = {"invité→hôte": 0, "hôte→invité": 0}
        self.discarded = dict.fromkeys(self.forwarded, 0)
        self.eof = {}
        self.error = None
        self.listener_thread = threading.Thread(target=self._accept, daemon=True)
        self.listener_thread.start()

    def _accept(self):
        guest = None
        try:
            while not self.stop.is_set():
                try:
                    guest, _ = self.listener.accept()
                    break
                except socket.timeout:
                    continue
            if guest is None:
                return
            host = socket.create_connection(HOST, timeout=5.0)
            self.sockets = (guest, host)
            for conn in self.sockets:
                conn.settimeout(0.25)
            for direction, source, destination in (("invité→hôte", guest, host), ("hôte→invité", host, guest)):
                thread = threading.Thread(target=self._copy, args=(direction, source, destination), daemon=True)
                self.threads.append(thread)
                thread.start()
        except OSError as error:
            if guest is not None:
                guest.close()
            if not self.stop.is_set():
                self.error = error

    def _copy(self, direction, source, destination):
        try:
            while not self.stop.is_set():
                try:
                    payload = source.recv(65536)
                except socket.timeout:
                    continue
                with self.lock:
                    if not payload:
                        self.eof[direction] = time.monotonic()
                        if not self.blocked:
                            destination.shutdown(socket.SHUT_WR)
                        return
                    if self.blocked:
                        self.discarded[direction] += len(payload)
                    else:
                        destination.sendall(payload)
                        self.forwarded[direction] += len(payload)
        except OSError as error:
            if not self.stop.is_set():
                self.error = error

    def block(self):
        with self.lock:
            if self.error is not None or len(self.sockets) != 2 or not all(self.forwarded.values()) or self.eof:
                raise AssertionError(f"Le pont ne transporte pas les deux sens : {self.error!r}")
            self.blocked = True
            return time.monotonic(), self.forwarded.copy()

    def snapshot(self):
        with self.lock:
            return self.forwarded.copy(), self.discarded.copy(), self.eof.copy(), self.error

    def close(self):
        self.stop.set()
        self.listener.close()
        self.listener_thread.join(timeout=6)
        for conn in self.sockets:
            conn.close()
        for thread in self.threads:
            thread.join(timeout=2)


def game_env(base_env, scratch, name):
    env = base_env.copy()
    for key in ("XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME"):
        location = scratch / name / key.lower()
        location.mkdir(parents=True, exist_ok=True)
        env[key] = str(location)
    env.pop("DISPLAY", None)
    return env


def run_match(scenario, journal, godot, base_env, scratch):
    with contextlib.ExitStack() as cleanup:
        command = [godot, "--headless", "--audio-driver", "Dummy", "--script", "res://tests/coupures.gd", "--"]
        host = GameProcess(f"{scenario}/hôte", command + ["host", scenario, HOST[0]],
                           game_env(base_env, scratch, f"{scenario}-host"), journal)
        cleanup.callback(host.close)
        host.wait_for("ECOUTE ", 25)
        bridge = None
        if scenario == "silence":
            bridge = SilenceBridge()
            cleanup.callback(bridge.close)
            journal.write("[pont local] 127.0.0.2:7777 → 127.0.0.1:7777")
        guest = GameProcess(f"{scenario}/invité", command + ["client", scenario, PROXY[0] if bridge else HOST[0]],
                            game_env(base_env, scratch, f"{scenario}-client"), journal)
        cleanup.callback(guest.close)
        _, host_json = host.wait_for("JEU ", 50)
        _, guest_json = guest.wait_for("JEU ", 50)
        host_game, guest_game = json.loads(host_json), json.loads(guest_json)
        if host_game["seed"] != guest_game["seed"] or host_game["mine"] != guest_game["distant"] \
                or host_game["distant"] != guest_game["mine"]:
            raise AssertionError("Les deux instances ne sont pas dans la même manche")
        if scenario == "guest_loss":
            interrupted = guest.kill_for_test()
            outcome, _ = host.wait_for("RESULTATS ", 9)
            host.expect_success(6)
            journal.write(f"[preuve] Résultats de l’hôte {outcome - interrupted:.3f} s après la mort de l’invité.")
        elif scenario == "host_loss":
            interrupted = host.kill_for_test()
            outcome, _ = guest.wait_for("MENU ", 9)
            guest.expect_success(6)
            journal.write(f"[preuve] Retour de l’invité au menu {outcome - interrupted:.3f} s après la mort de l’hôte.")
        else:
            blocked, passed = bridge.block()
            journal.write(f"[pont local] Trafic bloqué dans les deux sens, sockets maintenues ouvertes. Octets transmis avant le blocage : {passed}.")
            time.sleep(8.5)
            forwarded, discarded, eof, error = bridge.snapshot()
            if forwarded != passed or not all(discarded.values()) or eof or error is not None \
                    or host.process.poll() is not None or guest.process.poll() is not None:
                raise AssertionError(f"Coupure TCP prématurée ou pont inactif : {forwarded}, {discarded}, {eof}, {error!r}")
            journal.write(f"[pont local] Après {time.monotonic() - blocked:.3f} s : aucun FIN, aucun arrêt de processus, octets écartés {discarded}.")
            host_outcome, _ = host.wait_for("RESULTATS ", 9)
            guest_outcome, _ = guest.wait_for("MENU ", 9)
            host.expect_success(6)
            guest.expect_success(6)
            forwarded, discarded, eof, error = bridge.snapshot()
            if forwarded != passed or error is not None or set(eof) != set(passed) \
                    or any(stamp - blocked < 8.5 for stamp in eof.values()) \
                    or not (8.5 <= host_outcome - blocked <= 12.5 and 8.5 <= guest_outcome - blocked <= 12.5):
                raise AssertionError(f"Le pont a altéré les conditions du test de silence : {forwarded}, {discarded}, {eof}, {error!r}")
            journal.write(f"[preuve] Depuis le début du blocage : résultats après {host_outcome - blocked:.3f} s, menu après {guest_outcome - blocked:.3f} s.")
            close_times = {direction: round(stamp - blocked, 3) for direction, stamp in eof.items()}
            journal.write(f"[pont local] Fins de flux émises par les jeux après leurs délais : {close_times}. Octets d’essai écartés : {discarded}.")


def run_clipboard(journal, godot, xvfb, base_env, scratch):
    env = game_env(base_env, scratch, "clipboard")
    env["DISPLAY"] = DISPLAY
    env["LP_NUM_THREADS"] = "3"
    with (scratch / "xvfb.log").open("w+", encoding="utf-8") as xlog:
        display = subprocess.Popen([xvfb, DISPLAY, "-screen", "0", "1280x720x24", "-nolisten", "tcp"],
                                   env=env, stdout=xlog, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 8.0
            while not Path("/tmp/.X11-unix/X155").exists():
                if display.poll() is not None or time.monotonic() > deadline:
                    xlog.seek(0)
                    raise AssertionError(f"Xvfb {DISPLAY} indisponible : {xlog.read()}")
                time.sleep(0.05)
            if display.poll() is not None:
                raise AssertionError(f"Xvfb {DISPLAY} s’est arrêté avant le test")
            journal.write(f"[écran virtuel] Xvfb {DISPLAY}, PID d’essai {display.pid}, écoute TCP désactivée.")
            command = [godot, "--audio-driver", "Dummy", "--script", "res://tests/coupures.gd", "--", "clipboard"]
            client = GameProcess("invitation invalide", command, env, journal)
            try:
                client.wait_for("PRESSE-PAPIERS ", 30)
                client.expect_success(6)
            finally:
                client.close()
        finally:
            if display.poll() is None:
                display.terminate()
                display.wait(timeout=6)


def run_join_timeout(journal, godot, base_env, scratch):
    began = time.monotonic()
    command = [godot, "--headless", "--audio-driver", "Dummy", "--script", "res://tests/join_error.gd"]
    client = GameProcess("admission silencieuse", command, game_env(base_env, scratch, "join-timeout"), journal)
    try:
        client.wait_for("Tentative unique, délai de 20 s, formulaire conservé et annulation OK", 32)
        client.expect_success(5)
        journal.write(f"[preuve] Suite tests/join_error.gd réussie en {time.monotonic() - began:.3f} s (démarrage inclus).")
    finally:
        client.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--xvfb", default=shutil.which("Xvfb") or "/workspace/scratch/xvfb/usr/bin/Xvfb")
    parser.add_argument("--log", type=Path, default=ROOT / "preuves" / "0311" / "coupures.txt")
    args = parser.parse_args()
    journal = Journal(args.log)
    env = os.environ.copy()
    failed = False
    try:
        journal.write("Il Cono del Sol 0.3.11 — Étape 4 · Connexion et coupures en partie")
        journal.write(f"UTC : {datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds')}")
        journal.write("Production : main.tscn, scripts réels, uniquement 127.0.0.1 et 127.0.0.2. Aucun réglage réseau système modifié.")
        with tempfile.TemporaryDirectory(prefix="cono-coupures-") as temp:
            scratch = Path(temp)
            version = subprocess.check_output([args.godot, "--version"], env=game_env(env, scratch, "version"), text=True).strip()
            journal.write(f"Godot : {version}")
            scenarios = [
                ("Invité arrêté en pleine manche", lambda: run_match("guest_loss", journal, args.godot, env, scratch)),
                ("Hôte arrêté en pleine manche", lambda: run_match("host_loss", journal, args.godot, env, scratch)),
                ("Perte de trafic bidirectionnelle", lambda: run_match("silence", journal, args.godot, env, scratch)),
                ("Invitation invalide collée dans l’interface", lambda: run_clipboard(journal, args.godot, args.xvfb, env, scratch)),
                ("Délai d’admission et annulation", lambda: run_join_timeout(journal, args.godot, env, scratch)),
            ]
            for number, (title, scenario) in enumerate(scenarios, 1):
                journal.write(f"\n{number}. {title}")
                try:
                    scenario()
                except (AssertionError, OSError, subprocess.SubprocessError) as error:
                    journal.write(f"[ÉCHEC] {error}")
                    failed = True
                else:
                    journal.write("[RÉUSSI]")
            journal.write("\nBilan : au moins un scénario a échoué." if failed else "\nBilan : cinq scénarios réussis.")
    finally:
        journal.file.close()
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
