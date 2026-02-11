#!/bin/sh
set -eu # fail on error

CONFIG="/config/configuration.yml"
SECRET_FILE="/run/secrets/jwks_key"

# TODO[VCC-006]: Create entrypoint for authelia. It should support replicated deployments

# default environment variables
: "${DB_HOST:=127.0.0.1}"
: "${DB_NAME:=authelia}"
: "${DB_USER:=root}"
: "${DB_PASSWORD:=}"
: "${OIDC_PLUGIN_VERSION:=3.10.0}"
: "${OIDC_ENABLED:=0}"

# wait until database is alive
# We will use netcat (nc) to ping postgree
# Authelia image comes with netcat (nc) installed and apt is not available
echo "Waiting for DB at ${DB_HOST}..."
while ! nc -z "$DB_HOST" 5432; do
    echo "DB is not available yet, retrying in 5 seconds..."
    sleep 5
done
echo "DB is available, proceeding with initialization."


# Check if Authelia has been configured before via /config/.authelia-configured config files
if [ -f /config/.authelia-configured ]; then
    #Initialise database with createdb
    createdb -h "$DB_HOST" -O "authelia" authelia-db

# Inject jwks key from secrets
echo "Injecting jwks key from secrets"
# keep space indentation for yaml (ugh!)
JWKS_KEY=$(sed 's/^/          /' "$SECRET_FILE")
sed -i '/JWKS_PRIVATE_KEY_CONTENT/{
    r /dev/stdin
    d
}' "$CONFIG" <<EOF
$JWKS_KEY
EOF

echo "Initialize Authelia database schema"
authelia storage migrate up -c "$CONFIG"
# Mark Authelia as configured

# Execute the original entrypoint