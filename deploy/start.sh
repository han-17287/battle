#!/usr/bin/env bash
set -eu

web_pid=
PORT=10001 godot --headless --path /app/game --script res://network/hosted_server.gd &
game_pid=$!
trap 'kill "$game_pid" ${web_pid:+"$web_pid"} 2>/dev/null || true' EXIT
trap 'exit 0' TERM INT

for ((attempt=0; attempt<50; attempt++)); do
	if (echo >/dev/tcp/127.0.0.1/10001) 2>/dev/null; then
		break
	fi
	kill -0 "$game_pid"
	sleep 0.1
done
test "$attempt" -lt 50

caddy run --config /app/deploy/Caddyfile --adapter caddyfile &
web_pid=$!
wait -n "$game_pid" "$web_pid"
