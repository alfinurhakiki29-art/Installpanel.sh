#!/bin/bash

# INPUT
IP=$1
PASS=$2
DOMAIN_PANEL=$3
DOMAIN_NODE=$4
RAM=$5

echo "=== INSTALL PTERODACTYL AUTO ==="

# Update
apt update && apt upgrade -y

# Install dependencies
apt install -y curl wget sudo nginx mariadb-server redis-server software-properties-common

# Install PHP
add-apt-repository ppa:ondrej/php -y
apt update
apt install -y php8.1 php8.1-cli php8.1-gd php8.1-mysql php8.1-pdo php8.1-mbstring php8.1-tokenizer php8.1-bcmath php8.1-xml php8.1-fpm php8.1-curl zip unzip git

# Install Composer
curl -sS https://getcomposer.org/installer | php
mv composer.phar /usr/local/bin/composer

# Install NodeJS
curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
apt install -y nodejs

# Setup panel
cd /var/www/
mkdir pterodactyl
cd pterodactyl

curl -Lo panel.tar.gz https://github.com/pterodactyl/panel/releases/latest/download/panel.tar.gz
tar -xzvf panel.tar.gz
chmod -R 755 storage/* bootstrap/cache/

cp .env.example .env
composer install --no-dev --optimize-autoloader

php artisan key:generate --force

# Setup database
DB_PASS=$(openssl rand -base64 10)

mysql -e "CREATE DATABASE panel;"
mysql -e "CREATE USER 'ptero'@'127.0.0.1' IDENTIFIED BY '$DB_PASS';"
mysql -e "GRANT ALL PRIVILEGES ON panel.* TO 'ptero'@'127.0.0.1'; FLUSH PRIVILEGES;"

# Auto config env
sed -i "s/DB_PASSWORD=.*/DB_PASSWORD=$DB_PASS/" .env
sed -i "s/DB_USERNAME=.*/DB_USERNAME=ptero/" .env
sed -i "s/APP_URL=.*/APP_URL=http:\/\/$DOMAIN_PANEL/" .env

php artisan migrate --seed --force

# Create admin
php artisan p:user:make <<EOF
admin
admin@$DOMAIN_PANEL
admin
admin
yes
EOF

# Wings install
curl -L https://github.com/pterodactyl/wings/releases/latest/download/wings_linux_amd64 -o /usr/local/bin/wings
chmod +x /usr/local/bin/wings

mkdir -p /etc/pterodactyl
cd /etc/pterodactyl

cat > config.yml <<EOL
debug: false
uuid: auto
token_id: auto
token: auto
api:
  host: 0.0.0.0
  port: 8080
EOL

# Service wings
cat > /etc/systemd/system/wings.service <<EOL
[Unit]
Description=Pterodactyl Wings
After=docker.service

[Service]
User=root
WorkingDirectory=/etc/pterodactyl
ExecStart=/usr/local/bin/wings
Restart=always

[Install]
WantedBy=multi-user.target
EOL

systemctl daemon-reexec
systemctl enable wings
systemctl start wings

echo "=== INSTALL SELESAI ==="
echo "Panel: http://$DOMAIN_PANEL"
echo "Login: admin / admin"
