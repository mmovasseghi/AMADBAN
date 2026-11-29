#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

staging=$(mktemp -d)
trap 'rm -rf -- "$staging"' EXIT

# Compose requires these variables even when building without starting services.
export AMADBAN_DB_PASSWORD=build-placeholder
export AMADBAN_ADMIN_PASSWORD=build-placeholder
docker compose build --pull web
docker compose pull db
docker compose config --images > "$staging/images.txt"
mapfile -t images < "$staging/images.txt"

platform=$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "${images[0]}")
if [[ "$platform" != linux/* ]]; then
    printf 'Expected Linux images, got %s\n' "$platform" >&2
    exit 1
fi
for image in "${images[@]}"; do
    if [[ $(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image") != "$platform" ]]; then
        printf 'Image %s does not match bundle platform %s\n' "$image" "$platform" >&2
        exit 1
    fi
done

cp compose.yaml "$staging/"
cp docs/deployment-linux-offline.fa.md "$staging/README.md"
sed 's/^AMADBAN_PORT=.*/AMADBAN_PORT=/' .env.example > "$staging/.env.example"
docker save -o "$staging/amadban-images.tar" "${images[@]}"
mkdir -p dist
archive="dist/Amadban-Offline-Linux-${platform#linux/}.tar.gz"
tar -czf "$staging/bundle.tar.gz" -C "$staging" compose.yaml .env.example README.md amadban-images.tar
mv "$staging/bundle.tar.gz" "$archive"
printf '%s\n' "$archive"
