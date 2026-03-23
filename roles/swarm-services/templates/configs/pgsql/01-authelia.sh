#!/bin/bash
set -e

# TODO[VCC-012b]: Create the database and the user for Authelia
# Located in {{ data_dir }}/configs/pgsql

DB_NAME="autheliadb"
DB_USER="authelia"
: "${AUTHELIA_DB_PASSWORD:=authelia_pass}" 

# On pgsql, -c allow to pass command as if we were inside the pgsql shell

# Create user
psql -U forgejo -c "CREATE USER ${DB_USER} WITH PASSWORD '${AUTHELIA_DB_PASSWORD}';"

# Create database
psql -U forgejo -c "DROP DATABASE IF EXISTS ${DB_NAME};"
psql -U forgejo -c "CREATE DATABASE ${DB_NAME} OWNER ${DB_USER};"


# Grant privileges
psql -U forgejo -d ${DB_NAME} -c "GRANT ALL PRIVILEGES ON SCHEMA public TO ${DB_USER};"
psql -U forgejo -d ${DB_NAME} -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO ${DB_USER};"

echo "Database and user for authelia has beed successfully generated !"