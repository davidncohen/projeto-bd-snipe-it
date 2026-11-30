#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -z "${MYSQL_ROOT:-}" ]; then
  set -a; . <(tr -d '\r' < .env); set +a
  MYSQL_ROOT="docker compose exec -T db mysql --default-character-set=utf8mb4 -uroot -p$MYSQL_ROOT_PASSWORD"
  DUMP_ROOT="docker compose exec -T db mysqldump -uroot -p$MYSQL_ROOT_PASSWORD"
fi

$MYSQL_ROOT -e "DROP DATABASE IF EXISTS snipeit_proposta; CREATE DATABASE snipeit_proposta CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;" 2>/dev/null
$DUMP_ROOT --no-tablespaces --skip-triggers --ignore-table=snipeit.vw_ativos_detalhados \
  --ignore-table=snipeit.vw_patrimonio_por_departamento snipeit 2>/dev/null | $MYSQL_ROOT snipeit_proposta 2>/dev/null
$MYSQL_ROOT --table < sql/06_proposta_melhoria.sql 2>/dev/null | tee evidencias/06_07_proposta.txt
$MYSQL_ROOT --table --force < sql/07_testes_proposta.sql 2>&1 | grep -v "Using a password" | tee -a evidencias/06_07_proposta.txt
