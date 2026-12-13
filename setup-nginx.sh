#!/usr/bin/env bash
set -e

echo "=========================================="
echo " Nginx Reverse Proxy Auto Setup (Port 80)"
echo "=========================================="

if [ "$EUID" -ne 0 ]; then
  SUDO="sudo"
else
  SUDO=""
fi

# 1. Install Nginx
echo "[1/4] Installing Nginx..."
$SUDO apt-get update -y
$SUDO apt-get install -y nginx curl

# 2. Configure Nginx reverse proxy to 127.0.0.1:3001
echo "[2/4] Configuring Nginx..."
$SUDO tee /etc/nginx/sites-available/whatsapp-service > /dev/null <<'EOF'
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    location / {
        proxy_pass http://127.0.0.1:3001;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_cache_bypass $http_upgrade;
    }
}
EOF

# 3. Enable site & restart Nginx
echo "[3/4] Enabling site and restarting Nginx..."
$SUDO rm -f /etc/nginx/sites-enabled/default
$SUDO ln -sf /etc/nginx/sites-available/whatsapp-service /etc/nginx/sites-enabled/whatsapp-service
$SUDO nginx -t
$SUDO systemctl enable nginx
$SUDO systemctl restart nginx

# 4. Allow port 80 in UFW
echo "[4/4] Opening port 80 in firewall..."
if command -v ufw >/dev/null 2>&1; then
  $SUDO ufw allow 80/tcp || true
fi

VPS_IP=$(curl -s --max-time 5 https://api.ipify.org || hostname -I | awk '{print $1}')

echo ""
echo "=========================================="
echo " Nginx Setup Complete!"
echo "=========================================="
echo " New Service URL : http://${VPS_IP}"
echo " (No :3001 port needed!)"
echo "=========================================="
