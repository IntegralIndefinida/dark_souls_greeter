#!/bin/sh
# Tests the login with no window, against the fake greetd: a wrong password, then the right one. Nothing logs in.
cd "$(dirname "$0")" || exit 1
log=$(QT_QPA_PLATFORM=offscreen timeout 10 ./try.sh test.qml 2>&1)
fail() { printf '%s\n' "$log" "FAIL: $1" >&2; exit 1; }

# Every session in the menu must have its program installed.
for cmd in $(printf '%s\n' "$log" | sed -n 's/.*SESSION \([^ ]*\).*/\1/p'); do
    command -v "$cmd" >/dev/null || fail "the menu offers $cmd, which is not installed"
done

# The wrong password starts nothing; the right one starts the session, once.
got=$(printf '%s\n' "$log" | sed -n "s/^fakegreetd <-.*'type': '\([a-z_]*\)'.*/\1/p" | grep -v cancel_session | tr '\n' ' ')
[ "$got" = "create_session post_auth_message_response create_session post_auth_message_response start_session " ] ||
    fail "unexpected requests to greetd: $got"
echo "OK"
