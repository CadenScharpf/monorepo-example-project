#!/usr/bin/env bash
set -euo pipefail
if [[ $# -lt 1 ]]; then
  echo 'Usage: smoke-production.sh https://<origin> [--web-path PATH] [--api-path PATH]' >&2
  exit 2
fi
# Use the same app-owned Python smoke as CI without requiring host Python.
# Git Bash must pass the Docker mount and Linux container path unmodified.
cd "$(dirname "$0")"
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) scripts_dir=$(pwd -W); export MSYS_NO_PATHCONV=1 ;;
  *) scripts_dir=$(pwd -P) ;;
esac
docker run --rm --mount "type=bind,source=$scripts_dir,target=/smoke,readonly" \
  python:3.13-alpine python /smoke/smoke-production.py "$@"
