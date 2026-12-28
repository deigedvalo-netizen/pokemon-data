#!/usr/bin/env bash
# Keeps the price database in a GitHub Release instead of in git.
# Why: git rejects files over 100 MiB, which silently stopped collection on
# 2026-08-08. Release files can be up to 2 GiB and don't bloat the repo.
#
#   bash db_store.sh restore   download the newest database
#   bash db_store.sh save      check, compress and upload the database
set -euo pipefail

TAG="data"
DB="pokemon_prices.db"
KEEP=7   # number of older copies kept as backups

list_dbs() {  # oldest first; names contain a UTC timestamp, so they sort by age
  gh release view "$TAG" --json assets \
    --jq '.assets[] | select(.state == "uploaded") | .name | select(startswith("pokemon_prices-"))' | sort
}

case "${1:-}" in
restore)
  if ! gh release list --limit 100 --json tagName --jq '.[].tagName' > .releases; then
    echo "ERROR: could not reach GitHub releases. Stopping so no data is lost."; exit 1
  fi
  newest=""
  if grep -qx "$TAG" .releases; then newest="$(list_dbs | tail -n 1)"; fi
  rm -f .releases
  if [ -n "$newest" ]; then
    echo "Restoring $newest"
    gh release download "$TAG" --pattern "$newest" --output restored.db.gz --clobber
  else
    echo "First run: starting from the copy committed in git"
    cp "$DB.gz" restored.db.gz
  fi
  gunzip -c restored.db.gz > "$DB"
  rm -f restored.db.gz
  ;;
save)
  python - "$DB" <<'PY'
import sqlite3, sys
c = sqlite3.connect(sys.argv[1])
assert c.execute("PRAGMA quick_check").fetchone()[0] == "ok", "database is damaged"
n = c.execute("SELECT COUNT(*) FROM price_snapshots").fetchone()[0]
assert n > 0, "database is empty"
print(f"Database OK: {n:,} price rows")
PY
  gh release list --limit 100 --json tagName --jq '.[].tagName' > .releases
  if ! grep -qx "$TAG" .releases; then
    gh release create "$TAG" --title "Price data" --notes "Latest price database, updated by the collector."
  fi
  rm -f .releases
  name="pokemon_prices-$(date -u +%Y%m%dT%H%M%SZ).db.gz"
  gzip -9 -c "$DB" > "$name"
  gh release upload "$TAG" "$name"      # upload first, delete old copies after
  rm -f "$name"
  echo "Saved $name"
  list_dbs | head -n "-$KEEP" | while read -r old; do
    gh release delete-asset "$TAG" "$old" --yes || echo "Could not delete $old (harmless)"
  done
  ;;
*) echo "usage: bash db_store.sh restore|save"; exit 2 ;;
esac
