#!/bin/bash
# Build a security-patched piler image from upstream source.
#
# Usage: ./build.sh [-r git-ref] [-t image:tag] [-p]
#   -r  upstream git ref/tag/branch (default: master, i.e. includes fixes after the last release)
#   -t  image tag to produce        (default: local/piler:<version>-<date>)
#   -p  push the image after building (you must be logged in to the registry)
#
# Needs: docker, git, internet access. Run as a user that can use docker.
set -o errexit -o pipefail -o nounset

REF="master"; TAG=""; PUSH=0
while getopts "r:t:p" o; do
  case $o in r) REF=$OPTARG;; t) TAG=$OPTARG;; p) PUSH=1;; *) exit 1;; esac
done

HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$HERE/work"
SRC="$WORK/src"
OUT="$WORK/out"
DISTRO=resolute
ARCH=amd64
BUILDER="sutoj/builder:${DISTRO}"

mkdir -p "$WORK" "$OUT"
rm -rf "$OUT"/* 

if [[ -d "$SRC/.git" ]]; then
  git -C "$SRC" fetch --tags --force origin
else
  git clone https://github.com/jsuto/piler.git "$SRC"
fi
git -C "$SRC" checkout --force "$REF"
# when REF is a branch, move to the newest commit
git -C "$SRC" merge --ff-only "origin/$REF" 2>/dev/null || true
git -C "$SRC" clean -fdx -q

VERSION="$(cat "$SRC/VERSION")"
COMMIT="$(git -C "$SRC" rev-parse --short HEAD)"
TAG="${TAG:-local/piler:${VERSION}-$(date +%Y%m%d)}"
PACKAGE="piler_${VERSION}-${DISTRO}-${COMMIT}"
echo ">>> piler ${VERSION} @ ${COMMIT}  ->  ${TAG}"

echo ">>> Building .deb with ${BUILDER} (runs upstream unit tests)"
docker pull "$BUILDER"
docker run --rm --security-opt apparmor=unconfined \
  -e PROJECT_ID=piler -e DISTRO="$DISTRO" -e ARCH="$ARCH" \
  -e VERSION="$VERSION" -e COMMIT_ID="$COMMIT" -e BUILD_NUMBER=0 \
  -v "$SRC":/repo -v "$OUT":/data \
  "$BUILDER"

[[ -f "$OUT/${PACKAGE}_${ARCH}.deb" ]] || { echo "deb ${PACKAGE}_${ARCH}.deb not produced" >&2; ls "$OUT"; exit 1; }

echo ">>> Building image (pulls fresh ubuntu:26.04 and applies apt upgrades)"
CTX="$WORK/ctx"; rm -rf "$CTX"; mkdir -p "$CTX"
cp "$OUT/${PACKAGE}_${ARCH}.deb" "$CTX/${PACKAGE}_${ARCH}.deb"
cp "$SRC/docker/start.sh" "$HERE/Dockerfile" "$CTX/"
docker build --pull --no-cache \
  --build-arg PACKAGE="$PACKAGE" --build-arg TARGETARCH="$ARCH" \
  --build-arg PILER_VERSION="${VERSION}-${COMMIT}" \
  -t "$TAG" "$CTX"

echo ">>> Built $TAG"
[[ $PUSH -eq 1 ]] && docker push "$TAG"
echo "$TAG" > "$HERE/.last-image"
echo ">>> Next: ./scan.sh   (optional vulnerability scan), then set the piler image in docker-compose.yml to $TAG"
