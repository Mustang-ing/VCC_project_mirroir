#We specify the argument VERSION with a default value of 4.39.14. 
ARG VERSION=4.39.14 
FROM authelia/authelia:${VERSION}

#WORKDIR /app

# TODO[VCC-005]: Add a new entrypoint for authelia and use it to replace the original
COPY ./entrypoint.sh /entrypoint.sh 
RUN chmod +x /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]
