#!/usr/bin/env zsh
# Script para correr Flutter con Hot Reload automático al detectar cambios en lib/ o pubspec.yaml

cd "$(dirname "$0")"

PID_FILE="/tmp/flutter_arzsuite.pid"
rm -f "$PID_FILE"

# Watcher en segundo plano que envía SIGUSR1 (Hot Reload) cuando cambia cualquier archivo en lib/
# o SIGUSR2 (Hot Restart) cuando cambia pubspec.yaml
(
  python3 - <<'PY'
import os, time, signal

pid_file = "/tmp/flutter_arzsuite.pid"
watch_dir = "lib"
pubspec = "pubspec.yaml"

def snapshot():
    state = {}
    for d in ["lib", "web"]:
        if not os.path.exists(d):
            continue
        for root, _, files in os.walk(d):
            for f in files:
                if f.endswith((".dart", ".html", ".js", ".css", ".json")):
                    p = os.path.join(root, f)
                    try:
                        state[p] = os.path.getmtime(p)
                    except OSError:
                        pass
    return state

last_state = snapshot()
last_pubspec = os.path.getmtime(pubspec) if os.path.exists(pubspec) else 0

while True:
    time.sleep(0.8)
    if not os.path.exists(pid_file):
        continue
    try:
        with open(pid_file, "r") as pf:
            pid = int(pf.read().strip())
    except Exception:
        continue

    # Check pubspec.yaml -> SIGUSR2 (Hot Restart)
    if os.path.exists(pubspec):
        m = os.path.getmtime(pubspec)
        if m > last_pubspec:
            last_pubspec = m
            try:
                os.kill(pid, signal.SIGUSR2)
                print("\n⚡ [Auto-Reload] pubspec.yaml modificado -> ejecutando Hot Restart...")
            except ProcessLookupError:
                break
            continue

    # Check lib/**/*.dart -> SIGUSR1 (Hot Reload)
    curr = snapshot()
    if curr != last_state:
        last_state = curr
        try:
            os.kill(pid, signal.SIGUSR1)
            print("\n🔥 [Auto-Reload] Cambios detectados en lib/ -> ejecutando Hot Reload...")
        except ProcessLookupError:
            break
PY
) &
WATCHER_PID=$!

trap "kill $WATCHER_PID 2>/dev/null; rm -f $PID_FILE" EXIT INT TERM

echo "🚀 Iniciando Flutter con Hot Reload automático..."
flutter run -d web-server --web-port=8080 --pid-file="$PID_FILE" "$@"
