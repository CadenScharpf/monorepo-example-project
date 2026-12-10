#!/bin/bash
set -euo pipefail

compose_files=(-f docker-compose.yml)
if [[ ${1:-} == --ingress ]]; then
  compose_files+=(-f docker-compose.ingress.yml)
  shift
fi

docker compose --env-file .env "${compose_files[@]}" up -d --build "$@"
