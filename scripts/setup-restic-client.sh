#!/bin/bash
# Provision an idempotent restic push client using a pre-pinned backup host.

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    printf 'ERROR: run as root (sudo %s ...)\n' "$0" >&2
    exit 1
fi

if [[ $# -lt 2 ]]; then
    printf 'Usage: BACKUP_HOSTNAME=<private-host> %s <hosttag> <path1> [path2 ...]\n' "$0" >&2
    exit 1
fi

TAG=$1
shift
PATHS=("$@")

BACKUP_ALIAS=backup
BACKUP_HOSTNAME="${BACKUP_HOSTNAME:?Set BACKUP_HOSTNAME to the private backup host}"
BACKUP_PORT="${BACKUP_PORT:-22}"
BACKUP_USER="${BACKUP_USER:-restic}"
REPO_PATH="${REPO_PATH:-/srv/restic}"
REPO_URL="sftp:${BACKUP_ALIAS}:${REPO_PATH}"
PASSWORD_FILE="${RESTIC_PASSWORD_FILE:-/etc/restic/password}"
KEY=/root/.ssh/id_ed25519_restic
KNOWN_HOSTS=/root/.ssh/known_hosts
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
EXAMPLES_DIR="${SCRIPT_DIR}/../examples"
CONFIG_FILE=/etc/restic/client.conf

if [[ ! -f $PASSWORD_FILE ]]; then
    printf 'ERROR: missing repository password file: %s\n' "$PASSWORD_FILE" >&2
    printf 'Create it privately with mode 600 before provisioning. Do not place its contents in this repository.\n' >&2
    exit 1
fi
PASSWORD_MODE=$(stat -c '%a' "$PASSWORD_FILE")
if [[ $PASSWORD_MODE != 600 ]]; then
    printf 'ERROR: %s must have mode 600, found %s\n' "$PASSWORD_FILE" "$PASSWORD_MODE" >&2
    exit 1
fi

HOST_LOOKUP=$BACKUP_HOSTNAME
if [[ $BACKUP_PORT != 22 ]]; then
    HOST_LOOKUP="[${BACKUP_HOSTNAME}]:${BACKUP_PORT}"
fi
if ! ssh-keygen -F "$HOST_LOOKUP" -f "$KNOWN_HOSTS" >/dev/null; then
    printf 'ERROR: no pinned host key for %s in %s\n' "$HOST_LOOKUP" "$KNOWN_HOSTS" >&2
    printf 'Verify the host fingerprint out-of-band and add its key before provisioning. Host verification is not bypassed.\n' >&2
    exit 1
fi

printf '==> restic\n'
if ! command -v restic >/dev/null 2>&1; then
    if command -v apt-get >/dev/null 2>&1; then
        apt-get update -qq && apt-get install -y -qq restic
    elif command -v pacman >/dev/null 2>&1; then
        pacman -Sy --noconfirm restic
    else
        printf 'ERROR: no supported package manager (apt/pacman)\n' >&2
        exit 1
    fi
else
    printf '    already installed: %s\n' "$(restic version)"
fi

printf '==> dedicated service key\n'
install -d -m 700 /root/.ssh
if [[ ! -f $KEY ]]; then
    ssh-keygen -t ed25519 -f "$KEY" -N "" -C "${TAG}-restic-push" -q
fi
chmod 600 "$KEY"

printf '==> SSH alias %s with required host verification\n' "$BACKUP_ALIAS"
touch /root/.ssh/config
chmod 600 /root/.ssh/config
if ! grep -qxF "Host ${BACKUP_ALIAS}" /root/.ssh/config; then
    cat >> /root/.ssh/config <<EOF
Host ${BACKUP_ALIAS}
    HostName ${BACKUP_HOSTNAME}
    Port ${BACKUP_PORT}
    User ${BACKUP_USER}
    IdentityFile ${KEY}
    StrictHostKeyChecking yes
    UserKnownHostsFile ${KNOWN_HOSTS}
EOF
fi

printf '==> backup script and private client config\n'
install -D -m 700 "${SCRIPT_DIR}/restic-backup.sh" /usr/local/sbin/restic-backup
if [[ ! -e $CONFIG_FILE ]]; then
    install -d -m 700 /etc/restic
    {
        printf 'RESTIC_REPOSITORY=%q\n' "$REPO_URL"
        printf 'RESTIC_PASSWORD_FILE=%q\n' "$PASSWORD_FILE"
        printf 'BACKUP_TAG=%q\n' "$TAG"
        printf 'BACKUP_PATHS=('
        printf ' %q' "${PATHS[@]}"
        printf ')\n'
    } > "$CONFIG_FILE"
    chmod 600 "$CONFIG_FILE"
else
    printf '    preserving existing %s\n' "$CONFIG_FILE"
fi

printf '==> systemd timer\n'
install -m 644 "${EXAMPLES_DIR}/restic-backup.service" /etc/systemd/system/restic-backup.service
install -m 644 "${EXAMPLES_DIR}/restic-backup.timer" /etc/systemd/system/restic-backup.timer
systemctl daemon-reload
systemctl enable --now restic-backup.timer

cat <<DONE

============================================================
CLIENT PROVISIONED (${TAG})
============================================================

Authorize this device's public key on the private backup host.
Use the restricted authorization line; do not append an unrestricted key:

  restrict $(cat "${KEY}.pub")

The trust ceremony is deliberately manual. Do not authorize a key you
have not matched to this client, and do not publish the private key.

Then test from this machine:

  /usr/local/sbin/restic-backup
  restic -r ${REPO_URL} snapshots

Run a reviewed restore test before relying on the new client.
============================================================
DONE
