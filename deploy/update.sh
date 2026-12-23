#!/usr/bin/env bash
# ดึงโค้ดล่าสุดจาก GitHub แล้วรีสตาร์ตเว็บ (รันด้วย root บน server)
set -euo pipefail

APP_USER=aideploy
APP_HOME=/srv/aideploy
as_app() { runuser -u "$APP_USER" -- env HOME="$APP_HOME" "$@"; }
PY=$APP_HOME/venv/bin/python

# ครอบด้วยฟังก์ชัน เพื่อให้ bash อ่านครบก่อนที่ git pull จะเปลี่ยนไฟล์นี้
main() {
  cd "$APP_HOME/app"
  as_app git pull --ff-only
  as_app "$PY" -m pip install -q -r requirements.txt
  as_app "$PY" manage.py migrate --noinput
  as_app "$PY" manage.py collectstatic --noinput
  systemctl restart "$APP_USER"

  host=$(sed -n 's/^ALLOWED_HOSTS=\([^,]*\).*/\1/p' .env)
  for _ in {1..15}; do
    if curl -fs -o /dev/null --unix-socket "/run/$APP_USER/web.sock" \
      -H "Host: $host" -H "X-Forwarded-Proto: https" http://localhost/healthz; then
      echo "เว็บทำงานปกติ"
      return
    fi
    sleep 1
  done
  echo "เว็บไม่ตอบ ดูสาเหตุด้วย: journalctl -u $APP_USER -n 50" >&2
  return 1
}
main; exit
