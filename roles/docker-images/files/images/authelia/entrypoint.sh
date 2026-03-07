#!/bin/sh
set -eu # fail on error

CONFIG="/config/configuration.yml"
SECRET_FILE="/run/secrets/jwks_key"

#To add locks, we first need to map a shared directory between the replicas
# In our case, it's the directory "/config" from the bind volume (Docker-compose)
LOCKDIR="/config/authelia-init-lock"
#Then we need to write a helper to remove the directory once the critical task is over
#Cleanup function to remove the directory in case of sudden exit 
cleanup_perso() {
    if [ -d /config/authelia-init-lock ];then
    echo "Lock directory detected. Removing the lock..."
    rmdir "$LOCKDIR" 2>/dev/null || echo "Warning: Could not remove lock directory" #Redirect stderr into the void
    else
        echo "Lock directory not found. Perhaps another replicas is locking."
    fi
}

cleanup() {
   [ -d "$LOCKDIR" ] && rmdir "$LOCKDIR" 2>/dev/null || true
}
trap cleanup EXIT # When the EXIT signal is sent cleanup is called
# This particurlaly useful when the container who hold a lock fail to do an init process
#Instead of blocking everyone (Because we would never delete the LOCKDIR) he execute this procedure before dying 
#Compact version
#cleanup() {
#   [ -d "$LOCKDIR" ] && rmdir "$LOCKDIR" 2>/dev/null || true
#}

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
    echo "DB is not available yet, retrying..."
    sleep 5
done
echo "DB is available, proceeding with initialization. Waiting a bit to let it finish it's job"
sleep 20

 #Insertion of the key to JWKS_PRIVATE_KEY_CONTENT variable should always be done.
 echo "Injecting jwks key from secrets"

# keep space indentation for yaml (ugh!)
JWKS_KEY=$(sed 's/^/          /' "$SECRET_FILE")
sed -i '/JWKS_PRIVATE_KEY_CONTENT/{
    r /dev/stdin
    d
}' "$CONFIG" <<EOF
$JWKS_KEY
EOF

# Check if Authelia has been configured before via /config/.authelia-configured config files
if  [ ! -f /config/.authelia-configured ]; then
    if mkdir "$LOCKDIR";then
        echo "Lock acquired"
        echo "Configuration missing, generating a new one..."
        echo "Initialize Authelia database schema"
        if ! authelia storage migrate up -c "$CONFIG"; then
            echo "Error: Database migration failed" >&2
            exit 1
        fi

        # Mark Authelia as configured
        touch /config/.authelia-configured
        echo "Configuration finished, removing the lock..."
        rmdir "$LOCKDIR"
    #Case when a not her intance is configuring
    else
        while [ -d "$LOCKDIR" ]; do
            echo "Another container is configuring Authelia, waiting..."
            sleep 1
        done
        echo "Lock remove, skipping installation"
    fi
fi

echo "Configuration finished, executing original entrypoint.."

# Execute the original entrypoint

exec /app/entrypoint.sh "$@"