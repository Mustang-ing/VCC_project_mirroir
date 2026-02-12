ARG VERSION=11.0.8
FROM codeberg.org/forgejo/forgejo:${VERSION}

# TODO[VCC-007]: Add a new entrypoint for forgejo and use it to replace the original

COPY ./entrypoint.sh /entrypoint.sh 
RUN chmod +x /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]