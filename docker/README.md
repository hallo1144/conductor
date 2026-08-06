# Conductor Oracle Docker environment

This fork ships one supported local stack:

| Component | Implementation |
| --- | --- |
| Conductor persistence | Oracle XE 21.3 |
| Queue and workflow locks | Redis 6.2 |
| Workflow indexing | Elasticsearch 7.17 |
| Server and UI | Built from this repository |

The server image source is [server/Dockerfile](server/Dockerfile), and the runtime
configuration is [server/config/config-oracle.properties](server/config/config-oracle.properties).

From the repository root, run:

```bash
docker compose -f docker/docker-compose-oracle.yaml up --build
```

The compose project persists Oracle and Elasticsearch data in named volumes. A normal
`docker compose ... down` keeps the data; adding `--volumes` deletes the local database
and index volumes.

See [../DEVELOPMENT.md](../DEVELOPMENT.md) for ports, tests, branch policy, and the
GitHub Release process.
