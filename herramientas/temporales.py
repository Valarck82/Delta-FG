#!/usr/bin/env python3
"""Ejecuta una tarea de DeltaFG con temporales privados en el SSD."""

import argparse
import fcntl
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import time


MOUNT = Path("/mnt/juegos-linux")
ROOT = MOUNT / "DeltaFG-temp"
PREFIX = "deltafg-"
LOCK = ".deltafg-lock"


def check_root():
    if not MOUNT.is_mount():
        raise OSError(f"El SSD debe estar montado en {MOUNT}")
    if ROOT.is_symlink():
        raise OSError(f"El directorio temporal debe estar directamente en el SSD: {ROOT}")
    ROOT.mkdir(mode=0o700, exist_ok=True)
    if ROOT.stat().st_dev != MOUNT.stat().st_dev or not os.access(ROOT, os.W_OK | os.X_OK):
        raise OSError(f"Se requiere acceso de escritura en el SSD: {ROOT}")


def run_dir():
    """Devuelve la sesión gestionada activa, cuando ya estamos en una."""
    path = Path(os.environ.get("DELTAFG_TEMP_DIR", ""))
    if (path.parent == ROOT and path.name.startswith(PREFIX) and not path.is_symlink()
            and os.environ.get("TMPDIR") == str(path) and (path / LOCK).is_file()
            and MOUNT.is_mount()):
        return path
    return None


def ensure_managed(argv):
    path = run_dir()
    if path is None:
        os.execv(sys.executable, [sys.executable, str(Path(__file__).resolve()), "--", *argv])
    return path


def lock_is_busy(path):
    # Una sesión interrumpida puede tener hijos vivos con el descriptor heredado.
    with (path / LOCK).open("rb") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return True
        return False


def report_sessions(stream):
    for path in sorted(ROOT.iterdir()):
        if not path.name.startswith(PREFIX) or path.is_symlink() or not path.is_dir():
            continue
        try:
            if not lock_is_busy(path):
                print(f"Sin sesión activa, revisar antes de limpiar: {path}", file=stream)
        except FileNotFoundError:
            if path.is_dir():
                print(f"Sin metadatos, revisar antes de limpiar: {path}", file=stream)
    # Las investigaciones antiguas pueden haber dejado directorios en el tmpfs.
    for path in sorted(Path("/tmp").glob("deltafg-*")):
        if path.is_dir() and not path.is_symlink():
            print(f"Temporal antiguo, revisar antes de limpiar: {path}", file=stream)


def group_exists(proc):
    if proc is None:
        return False
    try:
        os.killpg(proc.pid, 0)
    except ProcessLookupError:
        return False
    return True


def run(argv):
    path = None
    proc = None
    interrupted = None
    deadline = None

    def forward(signum, _frame):
        nonlocal interrupted, deadline
        if interrupted is None:
            interrupted = signum
            deadline = time.monotonic() + 5
        if proc is not None:
            try:
                os.killpg(proc.pid, signum)
            except ProcessLookupError:
                pass

    signals = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)
    handlers = {sig: signal.signal(sig, forward) for sig in signals}
    try:
        path = Path(tempfile.mkdtemp(prefix=PREFIX, dir=ROOT))
        env = dict(os.environ, TMPDIR=str(path), TEMP=str(path), TMP=str(path), DELTAFG_TEMP_DIR=str(path))
        with (path / LOCK).open("xb") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            if interrupted is not None:
                return 128 + interrupted
            proc = subprocess.Popen(argv, env=env, start_new_session=True, pass_fds=(lock.fileno(),))
            if interrupted is not None:
                forward(interrupted, None)
            while True:
                try:
                    rc = proc.wait(timeout=.25)
                    break
                except subprocess.TimeoutExpired:
                    if deadline is not None and time.monotonic() >= deadline:
                        forward(signal.SIGKILL, None)
                        deadline = None
        if interrupted is not None:
            # El proceso principal puede salir primero. Da tiempo a sus hijos
            # para terminar o detén el grupo antes de intentar limpiar.
            while deadline is not None and group_exists(proc):
                if time.monotonic() >= deadline:
                    forward(signal.SIGKILL, None)
                    break
                time.sleep(.05)
            if group_exists(proc):
                end = time.monotonic() + 1
                while group_exists(proc) and time.monotonic() < end:
                    time.sleep(.05)
            return 128 + interrupted
        return rc if rc >= 0 else 128 - rc
    finally:
        try:
            if path is not None:
                if group_exists(proc) or ((path / LOCK).exists() and lock_is_busy(path)):
                    print(f"Se conserva la sesión con procesos activos: {path}", file=sys.stderr)
                else:
                    shutil.rmtree(path)
        finally:
            for sig, handler in handlers.items():
                signal.signal(sig, handler)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--listar", action="store_true", help="Detecta sesiones abandonadas sin eliminar archivos.")
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command[1:] if args.command[:1] == ["--"] else args.command
    if args.listar == bool(command):
        parser.error("Indica --listar o -- seguido de un comando.")
    try:
        check_root()
        if args.listar:
            report_sessions(sys.stdout)
            return 0
        report_sessions(sys.stderr)
        return run(command)
    except OSError as error:
        print(f"DeltaFG: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
