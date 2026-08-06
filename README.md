![Conductor](docs/img/logo.svg)

[![GitHub release](https://img.shields.io/github/v/release/itttm/conductor.svg)](https://github.com/itttm/conductor/releases)
[![License](https://img.shields.io/github/license/conductor-oss/conductor.svg)](http://www.apache.org/licenses/LICENSE-2.0)

## Conductor Oracle fork

This repository is an Oracle-enabled fork of Conductor OSS. Its immutable upstream
base is [`conductor-oss/conductor` `v3.21.3`](https://github.com/conductor-oss/conductor/tree/v3.21.3)
at commit `9da6a4ebdbd76f0b095aed2c26dad5a02b4ae795`.

- Long-lived development branch: `v3.21.3-oracle`
- Development version: `3.21.3-oracle-SNAPSHOT`
- Release tags: `v3.21.3-oracle.N`
- Distribution: executable server JAR and SHA-256 checksum in
  [GitHub Releases](https://github.com/itttm/conductor/releases)
- Development and release process: [DEVELOPMENT.md](DEVELOPMENT.md)

Oracle is the server persistence backend in this fork. Redis remains the queue and
workflow lock backend, and Elasticsearch 7 remains the indexing backend.


Conductor is a platform _originally_ created at Netflix to orchestrate microservices and events.
Conductor OSS is maintained by the team of developers at [Orkes](https://orkes.io/) along with the members of the open source community.

The latest version is [![Github release](https://img.shields.io/github/v/release/conductor-oss/conductor.svg)](https://GitHub.com/conductor-oss/conductor/releases)
## Conductor OSS
This is the new home for the Conductor open source going forward (previously hosted at Netflix/Conductor).

_The last published version of Netflix Conductor will be **3.15.0** which we will continue to support._

If you would like to participate in the roadmap and development, [please reach out](https://forms.gle/P2i1xHrxPQLrjzTB7).

## ⭐ This repository
Show support for the Conductor OSS.  Please help spread the awareness by starring this repo.

[![GitHub stars](https://img.shields.io/github/stars/conductor-oss/conductor.svg?style=social&label=Star&maxAge=)](https://GitHub.com/conductor-oss/conductor/)

## Getting Started

### Using Docker (Recommended)
Follow the steps below to launch the docker container:

```shell
docker compose -f docker/docker-compose-oracle.yaml up --build
```
* Navigate to http://localhost:5000 once the container starts to launch UI.
* APIs are accessible at http://localhost:8080
* Swagger Docs:http://localhost:8080/swagger-ui/index.html?configUrl=/api-docs/swagger-config#/

## Database Requirements

* Persistence: Oracle
* Queue and workflow locks: Redis
* Indexing: [Elasticsearch](https://www.elastic.co/) 7.x

## Configuration for various database backends

| Backend | Configuration |
|---|---|
| Oracle + Redis + ES7 | [config-oracle.properties](docker/server/config/config-oracle.properties) |

## Other Requirements
* JDK 17+
* UI requires Node 14 to build. Earlier Node versions may work but are untested.

###  Building From Source
Run `./gradlew :conductor-server:bootJar` to build the executable server JAR in
`server/build/libs/`. For the full Oracle validation command and the GitHub Release
procedure, see [DEVELOPMENT.md](DEVELOPMENT.md).

## Conductor OSS Roadmap
[See the roadmap for the Conductor](ROADMAP.md)

## Resources
#### [Slack Community](https://join.slack.com/t/orkes-conductor/shared_invite/zt-2hmxn0i3n-_W~a9rWMbvMoYmlJo3Y15g)
We have an active [community](https://join.slack.com/t/orkes-conductor/shared_invite/zt-2hmxn0i3n-_W~a9rWMbvMoYmlJo3Y15g) of Conductor users and contributors on the channel.
#### [Documentation Site](https://docs.conductor-oss.org/)
[Documentation](https://docs.conductor-oss.org/) and tutorial on how to use Conductor

[Discussion Forum](https://github.com/conductor-oss/conductor/discussions): Please use the forum for questions and discussing ideas and join the community.

### Conductor SDKs
Conductor supports creating workflows using JSON and Code.  
SDK support for creating workflows using code is available in multiple languages and can be found at https://github.com/conductor-sdk




## Get Support
There are several ways to get in touch with us:
* [Slack Community](https://join.slack.com/t/orkes-conductor/shared_invite/zt-xyxqyseb-YZ3hwwAgHJH97bsrYRnSZg)

## Contributors

<a href="https://github.com/conductor-oss/conductor/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=conductor-oss/conductor" />
</a>
