#!/bin/sh
set -eu # fail on error

LOCKDIR="/conf/forgejo-init-lock"

# default environment variables
: "${DB_HOST:=db}"
: "${DB_NAME:=forgejo}"
: "${DB_USER:=forgejo}"
: "${FORGEJO__DATABASE__PASSWD:=forgejo_pass}" #Ovewritten in Compse file
: "${FORGEJO_ADMIN_USER:=siteadmin}"
: "${FORGEJO_ADMIN_PASSWORD:=admin}" #Same
: "${FORGEJO_ADMIN_EMAIL:=admin@vcc.local}"
: "${FORGEJO_OIDC_URL:=https://auth.vcc.local}"
: "${FORGEJO_OIDC_SECRET:=forgejo_secret}"

cleanup() {
    echo "Cleanup of lock due to exit FLAG"
   [ -d "$LOCKDIR" ] && rmdir "$LOCKDIR" 2>/dev/null || true
}
trap cleanup EXIT

# Make forgejo trust our TLS certificate
#By updating /etc/ssl/certs and ca-certificates.crt or any cert in /usr/local/share/ca-certificates 
#It's because otherwise forgejo won't trus the JWKS key passed by Authelia since it's slef-signed
update-ca-certificates

# TODO[VCC-008]: Create entrypoint for forgejo. It should support replicated deployments

# This helper allows to run stuff as the forgejo user
# Looks like it's missing the `sudo` executable
# The "$@" is the actual cmd that you want to lauch with forego
# We call the helper without the parenthesis (We are not in C !)
#Potential issue over the usage of sudo (Not included in the image by default)
forgejo_cli() { su git -c "forgejo --config /data/gitea/conf/app.ini $*"; }

# Wait until database is alive
#  - port alive                         (bad)
#  - a mock query like 'SELECT 1' works (better)
#  Parameters 
# - c Execute a query
#  > /dev/null 2>&1 : Output of the cmd is sent to void, but STDOUT is redirected into our condition
echo "Checking if database is alive"

while ! nc -w 1 "$DB_HOST" 5432 < /dev/null ; do
    echo "DB has not started yet, retrying..."
    sleep 5
done
echo "DB is listenning on port 5432, checking it's readiness..."

#We will generate the .pgpass file to allow direct login without a prompt for postgre
echo "$DB_HOST:5432:$DB_NAME:$DB_USER:$FORGEJO__DATABASE__PASSWD" > .pgpass
chmod 0600 .pgpass 
export PGPASSFILE=.pgpass

while ! psql -h "$DB_HOST" -p 5432 -U "$DB_USER" -c "SELECT 1;"\
        > /dev/null 2>&1 ; do
    echo "DB not avaible. Retrying..."
    sleep 5
done 
echo "DB is ready"

# Check if it's the first run (see if /data/gitea/conf/app.ini exists)
if [ ! -f /data/.forgejo-configured ]; then
    if mkdir "$LOCKDIR"; then
        echo "Lock acquired"
        echo "First run detected"
        mkdir -p /data/gitea
        mkdir -p /data/queues
        mkdir -p /data/gitea/conf
        cp /conf/app.ini /data/gitea/conf/app.ini
        # Fix permission for data directory
        chown -R git:git /data/gitea
        chown -R git:git /data/queues

        # DB migration
        
        echo "Migrating to database"

        forgejo_cli migrate



        # Create admin user (if it does not exists already)
        # use `forgejo_cli admin user list` and `forgejo_cli admin user create`
        # Information found on https://forgejo.org/docs/next/admin/command-line/#admin-user-create
        #This steps is the configuration of the admin user (Like Wordpress)
        #We should pass parameters to the cmd to initialize the command
        
        #Warning this command also PING the database at the end of the migration process
        #If it's not ready other continaiers will skipp the rest of the config
        if ! forgejo_cli admin user list | grep -q admin; then
            echo "Creation of the admin user..."
            forgejo_cli admin user create \
                --username "${FORGEJO_ADMIN_USER}" \
                --password "${FORGEJO_ADMIN_PASSWORD}" \
                --email "${FORGEJO_ADMIN_EMAIL}" \
                --admin
        fi

            # Wait until authentication server is alive
        #  - port alive                         (bad)
        #  - check that the web server responds (better)
        #    Authelia exposes /api/health to check status
        #    For example: curl -kfsS https://auth.vcc.local/api/health returns {"status":"OK"}
        while ! curl -kfsS https://auth.vcc.local/api/health | grep -q '{"status":"OK"}'
        do
            echo "Waiting for the Authelia to startup..."
            sleep 5
        done

        # Setup authentication (if it does not exist) - This part is to setup the OICD connection between Forgejo and Authelia
        # We configure the information Forgejo send to OICD after a user login and authorization part
        # Information found on https://www.authelia.com/integration/openid-connect/clients/forgejo/
        #and https://forgejo.org/docs/next/admin/command-line/#admin-auth-add-oauth
        # use `forgejo_cli admin auth list` and `forgejo_cli admin auth add-oauth`
        #   --auto-discover-url is `https://auth.{{domain_name}}/.well-known/openid-configuration`
        #   --provider is openidConnect

        # If there is one line that mean we are just outputing the 1st column which is the default
        if [ $(forgejo_cli admin auth list | wc -l) -eq 1 ]; then
            echo "Adding OAuth settings..."
            forgejo_cli admin auth add-oauth \
            --auto-discover-url "https://auth.vcc.local/.well-known/openid-configuration"\
            --name "authelia" \
            --provider "openidConnect" \
            --key "forgejo" \
            --secret "${FORGEJO_OIDC_SECRET}"
            # If defined, ask for the following informations during the auth process. Openid is the default one 
            #--scopes " openid email profile groups " \

            echo "Configuration finished, removing the lock"
            touch /data/.forgejo-configured
            rmdir "$LOCKDIR"

        fi
    else
        while [ -d "$LOCKDIR" ]; do
            echo "Another container is configuring Authelia, waiting..."
            sleep 1
        done
        echo "Lock remove, skipping installation"
    fi
fi

# Execute the original entrypoint
echo " executing original entrypoint.."

# In Forgejo entrypoint is on /usr/bin/ WHY THOUGH ?!?
exec /usr/bin/entrypoint "$@"