#!/bin/sh
# What the container of render.yaml runs. Free plans have no background workers and no shell, so it migrates, makes the
# first account (refused, and harmless, once it exists) and runs the worker beside the server.
# A file, because Render hands the quotes of a `sh -c '...'` command to the shell as they are.

# The address Render gave the service, unless one is set
export AUTHORITY_URL="${AUTHORITY_URL:-$RENDER_EXTERNAL_URL}"

./authority db:migrate || exit 1
./authority accounts:create admin@example.com Administrator
./authority worker &
exec ./authority
