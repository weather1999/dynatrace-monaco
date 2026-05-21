#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/.env"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "ERROR: $ENV_FILE not found. Copy .env.example to .env and fill in your credentials."
  exit 1
fi

set -a
source "$ENV_FILE"
set +a

MONACO=/usr/local/bin/monaco
MANIFEST="$SCRIPT_DIR/manifest.yaml"

# Usage:
#   Platform (dashboards, workflows, documents):
#     ./deploy.sh --environment my-sandbox-platform --project labs-platform
#
#   Classic (settings, anomaly detection, openpipeline):
#     ./deploy.sh --environment my-sandbox --project labs
#
#   Both in sequence:
#     ./deploy.sh --environment my-sandbox-platform --project labs-platform && \
#     ./deploy.sh --environment my-sandbox --project labs
exec "$MONACO" deploy "$MANIFEST" "$@"
