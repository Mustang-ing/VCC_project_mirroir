#!/bin/sh
set -eu # fail on error

# TODO[VCC-010]: Create entrypoint for grafana. It should support replicated deployments

# default environment variables
: "${DB_HOST:=192.168.255.100}"

# Wait until database is alive. Grafana image comes with netcat (nc)
echo "Waiting for DB at ${DB_HOST}..."
while ! nc -w 1 "$DB_HOST" 5432 < /dev/null ; do
    echo "DB is not available yet, retrying in 5 seconds..."
    sleep 5
done
echo "DB is available, proceeding with initialization."

# Execute the original entrypoint

exec /app/entrypoint.sh "$@"