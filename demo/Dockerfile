ARG IMAGE=intersystemsdc/iris-community:2026.1-zpm
FROM $IMAGE
ARG SCRIPT
WORKDIR /home/irisowner/dev
COPY --chown=irisowner:irisowner . .
RUN iris start IRIS && iris session IRIS < demo/$SCRIPT && iris stop IRIS quietly
# The image's own entrypoint fails on first start in 2026.1-zpm (its irissqlcli namespace check breaks); the demo needs none of its init steps
ENTRYPOINT ["/tini", "--", "/iris-main"]
CMD ["--ISCAgent", "false"]
