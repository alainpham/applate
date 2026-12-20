#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
tag="${1:-latest}"

if [[ $# -gt 1 || ! "$tag" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$ ]]; then
    printf 'Usage: %s [tag]\n' "$0" >&2
    exit 2
fi

if ! command -v docker >/dev/null 2>&1; then
    printf 'Docker is required to build and push the container.\n' >&2
    exit 1
fi
if ! docker info >/dev/null 2>&1; then
    printf 'Cannot connect to Docker. Start Docker and check your socket permissions.\n' >&2
    exit 1
fi

image="alainpham/godot-template:$tag"
"$project_dir/build.sh" release
docker build --pull --tag "$image" "$project_dir"
docker push "$image"

printf '\nPublished %s\n' "$image"
printf 'Run locally: docker run --rm -p 8060:8060 %s\n' "$image"
