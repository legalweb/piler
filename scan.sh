#!/bin/bash
# Optional: scan the last built image for HIGH/CRITICAL CVEs using trivy (run via docker).
set -o errexit -o pipefail -o nounset
HERE="$(cd "$(dirname "$0")" && pwd)"
IMG="${1:-$(cat "$HERE/.last-image")}"
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock aquasec/trivy:latest \
  image --severity HIGH,CRITICAL --ignore-unfixed "$IMG"
