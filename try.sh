#!/bin/sh
# Try the greeter in a window, against a fake greetd. Password: "password". Nothing logs in.
cd "$(dirname "$0")" || exit 1
sock="${XDG_RUNTIME_DIR:-/tmp}/ds-greeter-try.sock"
rm -f "$sock" # left by the last run; else the wait below ends before the fake greetd listens
python3 dev/fakegreetd.py "$sock" &
pid=$!
trap 'kill $pid 2>/dev/null' EXIT
while [ ! -S "$sock" ]; do sleep 0.05; done
DS_GREETER_TRY=1 GREETD_SOCK="$sock" quickshell -p "${1:-shell.qml}" # test.sh passes test.qml
