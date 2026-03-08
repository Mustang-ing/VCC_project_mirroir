#!/bin/sh
set -eu # fail on error

# TODO[VCC-010]: Create entrypoint for grafana. It should support replicated deployments


# default environment variables
: "${DB_HOST:=db}"

#Grafana also need this as it used OIDC
update-ca-certificates

# Wait until database is alive. Grafana image comes with netcat (nc)
echo "Waiting for DB at ${DB_HOST}..."
while ! nc -w 1 "$DB_HOST" 5432 < /dev/null ; do
    echo "DB is not available yet, retrying in 5 seconds..."
    sleep 5
done
echo "DB is available, proceeding with initialization."


while ! curl -kfsS https://auth.vcc.local/api/health | grep -q '{"status":"OK"}'
do
    echo "Waiting for the Authelia to startup..."
    sleep 5
done

echo "Service Authelia is working, executing original entrypoint"


exec /run.sh "$@"