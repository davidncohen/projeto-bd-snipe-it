#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

[ -f .env ] || cp .env.exemplo .env
set -a; . <(tr -d '\r' < .env); set +a

DB="docker compose exec -T db mysql --default-character-set=utf8mb4 -uroot -p$MYSQL_ROOT_PASSWORD"

echo ">> Subindo os containers (a primeira vez baixa as imagens e demora alguns minutos)"
docker compose up -d

echo ">> Esperando o Snipe-IT terminar as migrations e abrir na porta $APP_PORT"
for i in $(seq 1 120); do
  code=$(curl -s -o /dev/null -w '%{http_code}' "http://localhost:$APP_PORT/login" || true)
  if [ "$code" = "200" ] || [ "$code" = "302" ]; then break; fi
  sleep 5
done
if [ "$code" != "200" ] && [ "$code" != "302" ]; then
  echo "O Snipe-IT não respondeu em 10 minutos. Veja os logs com: docker compose logs app"
  exit 1
fi

echo ">> Criando o usuário admin"
docker compose exec -T -u docker app php artisan snipeit:create-admin \
  --first_name=Admin --last_name=Grupo --email=admin@example.com --username=admin --password='Admin@12345' || true

echo ">> Gravando as configurações iniciais (equivale ao assistente /setup)"
$DB "$DB_DATABASE" -e "INSERT INTO settings (site_name, per_page, alert_email, default_currency, locale, email_domain, email_format, username_format, auto_increment_assets, auto_increment_prefix, brand, created_at, updated_at)
SELECT 'Snipe-IT - Projeto BD', 20, 'admin@example.com', 'BRL', 'pt-BR', 'example.com', 'filastname', 'filastname', 1, 'PAT-', 1, NOW(), NOW()
FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM settings);"
$DB -e "CREATE DATABASE IF NOT EXISTS snipeit_proposta CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
GRANT ALL ON snipeit_proposta.* TO '$DB_USERNAME'@'%';"

echo ">> Carregando os dados fictícios"
PYBASE=""
for c in "py -3" python3 python; do
  if $c -c "import sys; assert sys.version_info >= (3, 9)" >/dev/null 2>&1; then PYBASE="$c"; break; fi
done
if [ -z "$PYBASE" ]; then
  echo "Python 3.9+ não encontrado. Instale em https://www.python.org/downloads/ e rode de novo."
  exit 1
fi
[ -d .venv ] || $PYBASE -m venv .venv
if [ -x .venv/bin/python ]; then PY=.venv/bin/python; else PY=.venv/Scripts/python.exe; fi
$PY -m pip install -q -r carga/requirements.txt
$PY carga/gerar_dados.py --host 127.0.0.1 --port "$DB_HOST_PORT" \
  --user "$DB_USERNAME" --password "$DB_PASSWORD" --db "$DB_DATABASE"

echo "Pronto: http://localhost:$APP_PORT  (usuário admin / senha Admin@12345)"
