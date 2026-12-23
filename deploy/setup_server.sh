#!/usr/bin/env bash
# ติดตั้งครั้งแรกบน Ubuntu 22.04/24.04 (รันด้วย root, รันซ้ำได้)
#   bash setup_server.sh <GIT_URL> <IP หรือโดเมน>
set -euo pipefail

if [[ $EUID -ne 0 || $# -ne 2 ]]; then
  echo "วิธีใช้ (ด้วย root): bash setup_server.sh <GIT_URL> <IP หรือโดเมน>" >&2
  exit 1
fi
REPO_URL=$1
HOST=$2
if [[ ! $HOST =~ ^[A-Za-z0-9.-]+$ ]]; then
  echo "IP/โดเมนไม่ถูกต้อง: ใส่แค่ชื่อ ไม่ต้องมี http:// หรือ /" >&2
  exit 1
fi

APP_USER=aideploy
APP_HOME=/srv/aideploy
APP_DIR=$APP_HOME/app
cd /
as_app() { runuser -u "$APP_USER" -- env HOME="$APP_HOME" "$@"; }

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y python3-venv git nginx curl openssh-client

id "$APP_USER" &>/dev/null || adduser --system --group --home "$APP_HOME" "$APP_USER"

# repo แบบ private ใช้ deploy key ที่อ่านได้อย่างเดียว
if [[ $REPO_URL == git@github.com:* ]]; then
  as_app mkdir -p -m 700 "$APP_HOME/.ssh"
  KEY=$APP_HOME/.ssh/id_ed25519
  [[ -f $KEY ]] || as_app ssh-keygen -q -t ed25519 -N "" -C "$APP_USER@$HOST" -f "$KEY"
  export GIT_SSH_COMMAND="ssh -o StrictHostKeyChecking=accept-new"
  if ! as_app git ls-remote "$REPO_URL" >/dev/null; then
    echo
    echo "server ยังอ่าน repo ไม่ได้ เพิ่ม key นี้ใน GitHub: repo > Settings > Deploy keys แล้วรันคำสั่งเดิมอีกครั้ง"
    cat "$KEY.pub"
    exit 1
  fi
fi

[[ -d $APP_DIR/.git ]] || as_app git clone "$REPO_URL" "$APP_DIR"
[[ -d $APP_HOME/venv ]] || as_app python3 -m venv "$APP_HOME/venv"

if [[ ! -f $APP_DIR/.env ]]; then
  SECRET=$(python3 -c 'import secrets; print(secrets.token_urlsafe(50))')
  as_app install -m 600 /dev/null "$APP_DIR/.env"
  cat >"$APP_DIR/.env" <<EOF
DEBUG=0
SECRET_KEY=$SECRET
ALLOWED_HOSTS=$HOST
USE_HTTPS=0
EOF
fi

cat >/etc/systemd/system/$APP_USER.service <<EOF
[Unit]
Description=AI-Deployment (gunicorn)
After=network.target

[Service]
User=$APP_USER
Group=$APP_USER
WorkingDirectory=$APP_DIR
RuntimeDirectory=$APP_USER
ExecStart=$APP_HOME/venv/bin/gunicorn config.wsgi --workers 2 --bind unix:/run/$APP_USER/web.sock
Restart=on-failure
NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
EOF

# ไม่เขียนทับ config เดิม เพราะ certbot จะแก้ไฟล์นี้เมื่อเปิด HTTPS
SITE=/etc/nginx/sites-available/$APP_USER
if [[ ! -f $SITE ]]; then
  cat >"$SITE" <<EOF
server {
    listen 80;
    server_name $HOST;
    client_max_body_size 10m;

    location / {
        proxy_pass http://unix:/run/$APP_USER/web.sock;
        proxy_set_header Host \$host;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }
}
EOF
fi
ln -sf "$SITE" /etc/nginx/sites-enabled/$APP_USER
nginx -t

systemctl daemon-reload
systemctl enable "$APP_USER"
bash "$APP_DIR/deploy/update.sh"
systemctl reload nginx

# เปิดพอร์ตเว็บเฉพาะเมื่อเครื่องใช้ ufw อยู่แล้ว
if command -v ufw >/dev/null && ufw status | grep -q "Status: active"; then
  ufw allow "Nginx Full"
fi
echo "เสร็จแล้ว: http://$HOST"
