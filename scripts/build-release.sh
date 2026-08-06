#!/usr/bin/env bash

set -euo pipefail

readonly UPSTREAM_VERSION="3.21.3"
readonly UPSTREAM_COMMIT="9da6a4ebdbd76f0b095aed2c26dad5a02b4ae795"
readonly RELEASE_TAG="${1:-}"

if ! printf '%s\n' "${RELEASE_TAG}" | grep -Eq '^v3\.21\.3-oracle\.[1-9][0-9]*$'; then
    echo "Usage: $0 v3.21.3-oracle.N" >&2
    exit 2
fi

readonly RELEASE_VERSION="${RELEASE_TAG#v}"
readonly DIST_DIR="dist"
readonly ARTIFACT_NAME="conductor-server-${RELEASE_VERSION}-boot.jar"
readonly ARTIFACT_PATH="${DIST_DIR}/${ARTIFACT_NAME}"
readonly BUILD_ARTIFACT="server/build/libs/${ARTIFACT_NAME}"

if ! git merge-base --is-ancestor "${UPSTREAM_COMMIT}" HEAD; then
    echo "HEAD is not based on Conductor OSS v${UPSTREAM_VERSION} (${UPSTREAM_COMMIT})." >&2
    exit 1
fi

if git show-ref --verify --quiet refs/remotes/origin/v3.21.3-oracle \
    && ! git merge-base --is-ancestor HEAD refs/remotes/origin/v3.21.3-oracle; then
    echo "HEAD has not been merged into origin/v3.21.3-oracle." >&2
    exit 1
fi

./gradlew clean spotlessCheck \
    :conductor-oracle-persistence:test \
    :conductor-server:bootJar \
    -Pversion="${RELEASE_VERSION}" \
    --no-daemon

if [[ ! -f "${BUILD_ARTIFACT}" ]]; then
    echo "Expected release artifact was not produced: ${BUILD_ARTIFACT}" >&2
    exit 1
fi

mkdir -p "${DIST_DIR}"
cp "${BUILD_ARTIFACT}" "${ARTIFACT_PATH}"

if command -v sha256sum >/dev/null 2>&1; then
    (cd "${DIST_DIR}" && sha256sum "${ARTIFACT_NAME}" > "${ARTIFACT_NAME}.sha256")
else
    (cd "${DIST_DIR}" && shasum -a 256 "${ARTIFACT_NAME}" > "${ARTIFACT_NAME}.sha256")
fi

cat > "${DIST_DIR}/release-manifest.txt" <<EOF
release_tag=${RELEASE_TAG}
release_version=${RELEASE_VERSION}
upstream_version=${UPSTREAM_VERSION}
upstream_commit=${UPSTREAM_COMMIT}
source_commit=$(git rev-parse HEAD)
EOF

echo "Release assets created in ${DIST_DIR}/"
