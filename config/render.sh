#!/bin/sh
# What the container of render.yaml runs. Free plans have no background workers and no shell, so it migrates, makes the
# first account (refused, and harmless, once it exists) and runs the worker beside the server. Without REDIS_URL it runs a
# Redis here too, as Render gives a workspace one free Key Value: it keeps nothing when the container stops.
# A file, because Render hands the quotes of a `sh -c '...'` command to the shell as they are.

# The address Render gave the service, unless one is set
export AUTHORITY_URL="${AUTHORITY_URL:-$RENDER_EXTERNAL_URL}"

if [ -z "$REDIS_URL" ]; then
  # For this container only. Full, it refuses to write: it never drops a job or a counter
  redis-server --bind 127.0.0.1 --port 6379 --save "" --appendonly no --dir /tmp \
    --maxmemory 25mb --maxmemory-policy noeviction --loglevel warning &
  tries=0
  until redis-cli -h 127.0.0.1 ping 2>/dev/null | grep -q PONG; do
    tries=$((tries + 1))
    [ "$tries" -lt 50 ] || { echo "Redis did not start" >&2; exit 1; }
    sleep 0.2
  done
  export REDIS_URL=redis://127.0.0.1:6379/0
fi

./authority db:migrate || exit 1
./authority accounts:create admin@example.com Administrator
./authority worker &
exec ./authority
