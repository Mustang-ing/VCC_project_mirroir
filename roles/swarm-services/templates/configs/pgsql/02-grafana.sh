#!/bin/bash
set -e

# TODO[VCC-012c]: Create the database and the user for Grafana

DB_NAME="grafanadb"
DB_USER="grafana"
: "${GRAFANA_DB_PASSWORD:=grafana_pass}" #To modify to keep it secrets


# Create user
psql -U forgejo -c "CREATE USER ${DB_USER} WITH PASSWORD '${GRAFANA_DB_PASSWORD}';"

# Create database
psql -U forgejo -c "DROP DATABASE IF EXISTS ${DB_NAME};"
psql -U forgejo -c "CREATE DATABASE ${DB_NAME} OWNER ${DB_USER};"


# Grant privileges
psql -U forgejo -d ${DB_NAME} -c "GRANT ALL PRIVILEGES ON SCHEMA public TO ${DB_USER};"
psql -U forgejo -d ${DB_NAME} -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO ${DB_USER};"

echo "Database and user for Grafana has beed successfully generated !"