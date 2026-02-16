ARG VERSION=11.0.8
FROM codeberg.org/forgejo/forgejo:${VERSION}

# TODO[VCC-007]: Add a new entrypoint for forgejo and use it to replace the original

# Install PostgreSQL client to make a test query and create the /conf directory
# Note : forfejo is build with Alpine Linux (Thus no apt but apk)
RUN apk add --no-cache postgresql-client 
# RUN apk add --no-cache sudo && mkdir /conf 
COPY ./entrypoint.sh /entrypoint.sh 
RUN chmod +x /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]