#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -z "${MYSQL:-}" ]; then
  set -a; . <(tr -d '\r' < .env); set +a
  MYSQL="docker compose exec -T db mysql --default-character-set=utf8mb4 -u$DB_USERNAME -p$DB_PASSWORD"
fi

mkdir -p evidencias
for f in 01_inspecao_esquema 02_evidencias_analise 03_consultas 04_visoes 05_conferencia; do
  echo ">> sql/$f.sql"
  $MYSQL --table snipeit < "sql/$f.sql" 2>/dev/null > "evidencias/$f.txt"
done
echo "Saídas gravadas em evidencias/"
