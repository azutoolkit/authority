#!/bin/sh
# What the container of render.yaml runs. One service does it all, so it migrates, makes the
# first account (refused, and harmless, once it exists) and runs the worker beside the server. Without REDIS_URL it runs a
# Redis here too, as Render gives a workspace one free Key Value: it keeps nothing when the container stops.
# When one of them ends the container ends, and Render starts it again: Render's own check asks only whether the server
# answers, so that it does not keep a PostgreSQL awake that sleeps when nobody asks it anything.
# A file, because Render hands the quotes of a `sh -c '...'` command to the shell as they are.

# The address Render gave the service, unless one is set
export AUTHORITY_URL="${AUTHORITY_URL:-$RENDER_EXTERNAL_URL}"

redis=
if [ -z "$REDIS_URL" ]; then
  # For this container only. Full, it refuses to write: it never drops a job or a counter
  redis-server --bind 127.0.0.1 --port 6379 --save "" --appendonly no --dir /tmp \
    --maxmemory 25mb --maxmemory-policy noeviction --loglevel warning &
  redis=$!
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
worker=$!
./authority &
server=$!

# Render stops a container with TERM: each finishes what it holds, and Redis goes last, as the others still write to it
asked=
trap 'asked=yes' TERM INT
while [ -z "$asked" ] && kill -0 "$server" && kill -0 "$worker" && { [ -z "$redis" ] || kill -0 "$redis"; }; do
  sleep 1
done 2>/dev/null
[ -n "$asked" ] || echo "The server, the worker or Redis ended; stopping the others" >&2
kill "$server" "$worker" 2>/dev/null
wait "$server" "$worker"
if [ -n "$redis" ]; then
  kill "$redis" 2>/dev/null
  wait "$redis"
fi
[ -n "$asked" ]
