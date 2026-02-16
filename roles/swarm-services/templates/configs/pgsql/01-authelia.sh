#!/bin/bash
set -e

# TODO[VCC-012b]: Create the database and the user for Authelia
# Located in {{ data_dir }}/configs/pgsql

DB_NAME="autheliadb"
DB_USER="authelia"
DB_PASS="authelia_pass" #To modify to keep it secrets

# On pgsql, -c allow to pass command as if we were inside the pgsql shell

# Create user
psql -U postgres -c "CREATE USER ${DB_USER} WITH PASSWORD '${DB_PASS}' IF NOT EXISTS;"

# Create database
psql -U postgres -c "CREATE DATABASE ${DB_NAME} OWNER ${DB_USER} psql -U postgres -c "CREATE USER ${DB_USER} WITH PASSWORD '${DB_PASS}' IF NOT EXISTS;"
;"

# Grant privileges
psql -U postgres -d ${DB_NAME} -c "GRANT ALL PRIVILEGES ON SCHEMA public TO ${DB_USER};"
psql -U postgres -d ${DB_NAME} -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO ${DB_USER};"

echo "Database and user for authelia has beed successfully generated !"