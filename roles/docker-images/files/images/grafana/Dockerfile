ARG VERSION=12.3
FROM grafana/grafana:${VERSION}

USER root

# TODO[VCC-009]: Add a new entrypoint for grafana and use it to replace the original
# The copy of the entrypoint cannot be as grafana
COPY ./entrypoint.sh /entrypoint.sh 
RUN chmod +x /entrypoint.sh 
#USER grafana
ENTRYPOINT ["/entrypoint.sh"]




