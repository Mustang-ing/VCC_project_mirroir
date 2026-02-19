#!/bin/sh
set -eu # fail on error

#Set retry variable to wait for Authelia
RETRY=10
RETRY_DB=15

#THis would have worked only outside the container :hostname -> d9bcd7076477
#Use to extract the domain name as domainname return (none)
#DOMAIN_NAME=$(hostname -a | awk '{print $NF}' | cut -d. -f2-)

# default environment variables
: "${DB_HOST:=db}"
: "${DB_USER:=forgejo}"
: "${DB_PASSWORD:=forgejo_pass}" #This need to be changed 
: "${FORGEJO_ADMIN_USER:=siteadmin}"
: "${FORGEJO_ADMIN_PASSWORD:=admin}"
: "${FORGEJO_ADMIN_EMAIL:=admin@vcc.local}"
: "${FORGEJO_OIDC_URL:=https://auth.vcc.local}"
: "${FORGEJO_OIDC_CLIENT_ID:=forgejo}" #Normaly should be changed for a unique value for every client. We could generate a 64 ranndom characters with openssl or authelia crypto rand
#Check  https://www.authelia.com/reference/guides/generating-secure-values/#generating-a-random-alphanumeric-string for more information
: "${FORGEJO_OIDC_CLIENT_SECRET:=forgejo_secret}"   #Idem should be changed
: "${VAULTED_FORGEJO_OIDC_CLIENT_SECRET:=$ANSIBLE_VAULT;1.1;AES256
          66346535376234323063643666643232373236306664343434353530616538333338613266646536
          3339643030636337333834633637356635363365303065630a313565343563346663313162336234
          35343333663437326462663263666630393536393837353234633932336133653532623737666537
          3633306239376336340a386637303533303436636166376338346137353137356232653531653233
          66613835656566656165333138326163616232346430383938613530333430353666}" #No comment

#We export the password to automatically login to the postgre
export PGPPASSWORD="$DB_PASSWORD" 

# Make forgejo trust our TLS certificate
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


#while ! psql -h "$DB_HOST" -p 5432 -U "$DB_USER" -c "SELECT 1;"\
#        > /dev/null 2>&1 ; do
#    if [ "$RETRY_DB" -le 0 ]; then
#        echo "Error : Unable to contact Postgree server exiting."
#        exit 1
#    else
#        echo "DB not avaible. Retrying..."
#        RETRY_DB=$((RETRY_DB - 1))
#        sleep 5
#    fi
#done 
#echo "DB is avaible"
#sleep 20



# Check if it's the first run (see if /data/gitea/conf/app.ini exists)
if [ ! -f /data/gitea/conf/app.ini ]; then
    echo "First run detected"
    mkdir -p /data/gitea
    mkdir -p /data/queues
    mkdir -p /data/gitea/conf
    cp /conf/app.ini /data/gitea/conf/app.ini
    # Fix permission for data directory
    chown -R git:git /data/gitea
    chown -R git:git /data/queues

    # DB migration
    echo "Initialize forgejo database"
    forgejo_cli migrate
fi


# Create admin user (if it does not exists already)
# use `forgejo_cli admin user list` and `forgejo_cli admin user create`
# Information found on https://forgejo.org/docs/next/admin/command-line/#admin-user-create
#This steps is the configuration of the admin user (Like Wordpress)
#We should pass parameters to the cmd to initialize the command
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
while ! curl -kfsS https://auth.vcc.local/api/health | grep '{"status":"OK"}'
do
    if [ "$RETRY" -le 0 ]; then
        echo "Error : Unable to contact Authelia server."
        exit 1
    else
        RETRY=$((RETRY - 1))
        echo "Waiting for the Authelia to startup..."
        sleep 5
    fi
done

# Setup authentication (if it does not exist) - This part is to setup the OICD connection between Forgejo and Authelia
# We configure the information Forgejo send to OICD after a user login and authorization part

# use `forgejo_cli admin auth list` and `forgejo_cli admin auth add-oauth`
#   --auto-discover-url is `https://auth.{{domain_name}}/.well-known/openid-configuration`
#   --provider is openidConnect

# If there is one line that mean we are just outputing the 1st column which is the default
if [ $(forgejo_cli admin auth list | wc -l) -eq 1 ]; then
    echo "Adding OAuth settings..."
    forgejo_cli admin auth add-oauth \
     --auto-discover-url "https://auth.vcc.local/.well-known/openid-configuration"\
     --provider "openidConnect"
fi
# Execute the original entrypoint
echo "Configuration finished, executing original entrypoint.."

# In Forgejo entrypoint is on /usr/bin/ WHY THOUGH ?!?
exec /usr/bin/entrypoint "$@"