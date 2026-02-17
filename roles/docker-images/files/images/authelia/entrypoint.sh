#!/bin/sh
set -eu # fail on error

CONFIG="/config/configuration.yml"
SECRET_FILE="/run/secrets/jwks_key"

RETRY_DB=15
# TODO[VCC-006]: Create entrypoint for authelia. It should support replicated deployments

# default environment variables - Can be overwriten 
: "${DB_HOST:=db}" #The DB is on another container not in this one (Don't use localhost)
: "${DB_USER:=authelia}"
: "${DB_PASSWORD:=authelia_pass}"
: "${DB_NAME:=autheliadb}"
: "${OIDC_PLUGIN_VERSION:=3.10.0}"
: "${OIDC_ENABLED:=0}"

# wait until database is alive

# Authelia image comes with netcat (nc) installed and apt is not available
# We will use netcat (nc) from Busy-Box to ping postgree which is minimalist
# Thus using -v,-z won't work
# -w Is just a timeout
echo "Waiting for DB at ${DB_HOST}..."
while ! nc -w 1 "$DB_HOST" 5432 < /dev/null ; do
    if [ "$RETRY_DB" -le 0 ]; then
        echo "Error : Unable to contact Postgree server exiting."
        exit 1
    else
        echo "DB is not available yet, retrying..."
        RETRY_DB=$((RETRY_DB - 1))
        sleep 5
    fi
done
echo "DB is available, proceeding with initialization. Waiting a bit to let it finish it's job"
sleep 20

# Check if Authelia has been configured before via /config/.authelia-configured config files
if  [ ! -f /config/.authelia-configured ]; then

echo "Configuration missing, generating a new one.."
#Check that we have created this KEY FOR ONCEEEEEEEEEEEEEE 
#ls -R -l /run/secrets
# Inject jwks key from secrets to config of Authelia
echo "Injecting jwks key from secrets"
# keep space indentation for yaml (ugh!)
#if [! -f /run/secrets/jwks_key ]; then 
#    echo "Warning key is not found attempting to found it"
#    if [! -f /run/secrets/jwks.key ]; then
#        echo "The key is really missing it's over"
#        exit 1
#    else
#        echo "The key has been found is path is /run/secrets/jwks.key"
#        exit 1
#    fi
#fi

JWKS_KEY=$(sed 's/^/          /' "$SECRET_FILE")
sed -i '/JWKS_PRIVATE_KEY_CONTENT/{
    r /dev/stdin
    d
}' "$CONFIG" <<EOF
$JWKS_KEY
EOF

echo $JWKS_KEY


echo "Initialize Authelia database schema"
authelia storage migrate up -c "$CONFIG"

# Mark Authelia as configured
touch /config/.authelia-configured

echo "Configuration finished."

fi

echo "Configuration found, executing original entrypoint.."

# Execute the original entrypoint

exec /app/entrypoint.sh "$@"