#!/usr/bin/env bash
set -e

echo "=========================================="
echo " School WhatsApp Service - VPS Auto Setup"
echo "=========================================="

# Check root / sudo
if [ "$EUID" -ne 0 ]; then
  SUDO="sudo"
else
  SUDO=""
fi

# 1. Update apt & install Node.js 20 if not installed
if ! command -v node >/dev/null 2>&1 || [ "$(node -v | cut -d. -f1 | tr -d 'v')" -lt 18 ]; then
  echo "[1/6] Installing Node.js 20..."
  if [ "$EUID" -ne 0 ]; then
    curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
  else
    curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
  fi
  $SUDO apt-get install -y nodejs
else
  echo "[1/6] Node.js $(node -v) already installed."
fi

# 2. Install Chrome/Puppeteer system libraries
echo "[2/6] Installing Chrome/Puppeteer dependencies..."
$SUDO apt-get update -y
$SUDO apt-get install -y ca-certificates fonts-liberation libatk-bridge2.0-0 libatk1.0-0 \
  libcups2 libdrm2 libgbm1 libgtk-3-0 libnspr4 libnss3 libxcomposite1 libxdamage1 libxfixes3 \
  libxkbcommon0 libxrandr2 xdg-utils openssl curl
$SUDO apt-get install -y libasound2t64 || $SUDO apt-get install -y libasound2

# 3. Generate random API_KEY & create .env
echo "[3/6] Configuring .env with a random API_KEY..."
API_KEY=$(openssl rand -hex 24)
cat > .env <<EOF
API_KEY=${API_KEY}
PORT=3001
HOST=0.0.0.0
SEND_GAP_SECONDS=2
EOF

# 4. Install npm dependencies
echo "[4/6] Installing npm packages..."
npm install

# 5. Install PM2 & start the service
echo "[5/6] Setting up PM2..."
if ! command -v pm2 >/dev/null 2>&1; then
  $SUDO npm install -g pm2
fi

pm2 delete school-whatsapp >/dev/null 2>&1 || true
pm2 start index.js --name school-whatsapp
pm2 save

# Enable PM2 startup on reboot
STARTUP_CMD=$(pm2 startup systemd -u "$USER" --hp "$HOME" 2>/dev/null | grep "sudo " | tail -n 1 || true)
if [ -n "$STARTUP_CMD" ]; then
  eval "$STARTUP_CMD" || true
fi

# 6. Open firewall port 3001 if UFW is installed
echo "[6/6] Configuring firewall (port 3001)..."
if command -v ufw >/dev/null 2>&1; then
  $SUDO ufw allow 3001/tcp || true
fi

# Detect public IP
VPS_IP=$(curl -s --max-time 5 https://api.ipify.org || hostname -I | awk '{print $1}')

echo ""
echo "=========================================="
echo " Setup Complete! Service is running."
echo "=========================================="
echo " Service URL : http://${VPS_IP}:3001"
echo " API Key     : ${API_KEY}"
echo "=========================================="
echo " Paste these in your School Software:"
echo " Admin -> RFID Attendance -> WhatsApp Settings"
echo "=========================================="
echo " Useful commands:"
echo "   pm2 status"
echo "   pm2 logs school-whatsapp"
echo "=========================================="
