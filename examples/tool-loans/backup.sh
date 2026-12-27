#!/usr/bin/env bash
# Nightly copy of the loan database. Keeps the newest seven copies.
set -uo pipefail

DB=${LOANS_DB:-loans.db}
DEST=${LOANS_BACKUP_DIR:-/var/backups/tool-loans}

mkdir -p "$DEST"
cp "$DB" "$DEST/loans-$(date +%a-%Y%m%d).db"

# Remove everything but the newest seven.
find "$DEST" -name 'loans-*.db' | sort -r | tail -n +8 | xargs -r rm --
echo "backup finished"
