#!/bin/bash
# Run one configured restic backup using a private client config.

set -euo pipefail

CONFIG_FILE="${RESTIC_CONFIG:-/etc/restic/client.conf}"
if [[ ! -f $CONFIG_FILE ]]; then
    printf 'ERROR: missing client config: %s\n' "$CONFIG_FILE" >&2
    exit 1
fi

# shellcheck source=/dev/null
. "$CONFIG_FILE"

: "${RESTIC_REPOSITORY:?RESTIC_REPOSITORY must be set in $CONFIG_FILE}"
: "${RESTIC_PASSWORD_FILE:?RESTIC_PASSWORD_FILE must be set in $CONFIG_FILE}"
: "${BACKUP_TAG:?BACKUP_TAG must be set in $CONFIG_FILE}"

if [[ -z ${BACKUP_PATHS+x} || ${#BACKUP_PATHS[@]} -eq 0 ]]; then
    printf 'ERROR: BACKUP_PATHS must contain at least one path\n' >&2
    exit 1
fi

if [[ ! -f $RESTIC_PASSWORD_FILE ]]; then
    printf 'ERROR: missing restic password file: %s\n' "$RESTIC_PASSWORD_FILE" >&2
    exit 1
fi

export RESTIC_PASSWORD_FILE

exec restic -r "$RESTIC_REPOSITORY" backup "${BACKUP_PATHS[@]}" \
    --tag "$BACKUP_TAG" \
    --exclude-caches \
    --exclude='**/node_modules' \
    --exclude='**/.venv' \
    --exclude='**/__pycache__' \
    --exclude='**/.cache'
