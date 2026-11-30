#!/usr/bin/env bash
set -euo pipefail
RAIZ="$(cd "$(dirname "$0")/.." && pwd)"
export DEBIAN_FRONTEND=noninteractive

sudo apt-get update
sudo apt-get install -y mysql-server git unzip composer php8.3-cli php8.3-mysql php8.3-xml php8.3-mbstring \
  php8.3-curl php8.3-zip php8.3-gd php8.3-bcmath php8.3-intl php8.3-ldap python3-pip
sudo service mysql start

sudo mysql -e "CREATE DATABASE IF NOT EXISTS snipeit CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'snipeit'@'localhost' IDENTIFIED BY 'snipeit';
GRANT ALL ON snipeit.* TO 'snipeit'@'localhost';
GRANT ALL ON snipeit_proposta.* TO 'snipeit'@'localhost';"

cd "$RAIZ"
[ -d snipe-it ] || git clone --depth 1 --branch v8.8.4 https://github.com/grokability/snipe-it.git snipe-it
cd snipe-it
composer install --no-dev --prefer-dist --no-interaction
cp -n .env.example .env || true
sed -i -e 's/^DB_DATABASE=.*/DB_DATABASE=snipeit/' -e 's/^DB_USERNAME=.*/DB_USERNAME=snipeit/' \
       -e 's/^DB_PASSWORD=.*/DB_PASSWORD=snipeit/' -e 's/^DB_HOST=.*/DB_HOST=127.0.0.1/' \
       -e 's#^APP_URL=.*#APP_URL=http://localhost:8000#' .env
php artisan key:generate --force
php artisan migrate --force
php artisan snipeit:create-admin --first_name=Admin --last_name=Grupo --email=admin@example.com \
  --username=admin --password='Admin@12345' || true
sudo mysql snipeit -e "INSERT INTO settings (site_name, per_page, alert_email, default_currency, locale, email_domain, email_format, username_format, auto_increment_assets, auto_increment_prefix, brand, created_at, updated_at)
SELECT 'Snipe-IT - Projeto BD', 20, 'admin@example.com', 'BRL', 'pt-BR', 'example.com', 'filastname', 'filastname', 1, 'PAT-', 1, NOW(), NOW()
FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM settings);"

cd "$RAIZ"
pip install --break-system-packages -r carga/requirements.txt
python3 carga/gerar_dados.py

echo "Para abrir a aplicação: cd snipe-it && php artisan serve --host=0.0.0.0 --port=8000"
echo "Acesse http://localhost:8000  (admin / Admin@12345)"
