# AI-Deployment

เว็บ Django 5.2 LTS พร้อมสคริปต์ deploy ขึ้น DigitalOcean Droplet (Ubuntu + Nginx + Gunicorn)

## 1. รันในเครื่อง (Windows PowerShell)

ต้องมี Python 3.10 ขึ้นไป

```powershell
python -m venv venv
.\venv\Scripts\python -m pip install -r requirements.txt
copy .env.example .env
.\venv\Scripts\python manage.py migrate
.\venv\Scripts\python manage.py createsuperuser
.\venv\Scripts\python manage.py runserver
```

เปิด http://127.0.0.1:8000 และรันเทสต์ด้วย `.\venv\Scripts\python manage.py test`

## 2. อัปขึ้น GitHub

สร้าง repo เปล่าชื่อ `AI-Deployment` บน GitHub (ไม่ต้องติ๊กเพิ่ม README) แล้วรัน:

```powershell
git init -b main
git add .
git commit -m "Initial Django project"
git remote add origin https://github.com/USERNAME/AI-Deployment.git
git push -u origin main
```

`.env` และ `db.sqlite3` อยู่ใน `.gitignore` จึงไม่ถูกอัปขึ้นไป

## 3. ติดตั้งบน Droplet ครั้งแรก

ใช้ Ubuntu 22.04 หรือ 24.04 ส่งสคริปต์จากเครื่องเราแล้วเข้า server:

```powershell
scp deploy/setup_server.sh root@SERVER_IP:/root/
ssh root@SERVER_IP
```

บน server เลือกคำสั่งตามชนิด repo:

```bash
# repo แบบ public
bash setup_server.sh https://github.com/USERNAME/AI-Deployment.git SERVER_IP

# repo แบบ private: รอบแรกจะแสดง key ให้นำไปเพิ่มใน GitHub แล้วรันซ้ำ
bash setup_server.sh git@github.com:USERNAME/AI-Deployment.git SERVER_IP
```

ถ้ามีโดเมนที่ชี้มา server แล้ว ใส่โดเมนแทน `SERVER_IP` ท้ายคำสั่งได้เลย
ถ้าใช้ DigitalOcean Cloud Firewall ให้เปิดพอร์ต 80 และ 443

สร้างผู้ดูแลบน server:

```bash
cd /srv/aideploy/app
runuser -u aideploy -- ../venv/bin/python manage.py createsuperuser
```

## 4. อัปเดตครั้งต่อไป

```powershell
git add .
git commit -m "อธิบายสิ่งที่แก้"
git push
ssh root@SERVER_IP "bash /srv/aideploy/app/deploy/update.sh"
```

## 5. เปิด HTTPS (ต้องมีโดเมน)

ก่อนเปิด HTTPS รหัสผ่านที่กรอกในหน้า admin จะถูกส่งแบบไม่เข้ารหัส จึงควรทำขั้นนี้ก่อนใช้งานจริง

```bash
apt install -y certbot python3-certbot-nginx
certbot --nginx -d example.com
sed -i 's/^USE_HTTPS=.*/USE_HTTPS=1/' /srv/aideploy/app/.env
systemctl restart aideploy
```

ถ้าติดตั้งครั้งแรกด้วย IP ให้แก้ `ALLOWED_HOSTS` ใน `.env` และ `server_name` ใน
`/etc/nginx/sites-available/aideploy` เป็นโดเมนก่อน แล้วรัน `systemctl reload nginx`

## เมื่อมีปัญหา

```bash
journalctl -u aideploy -n 50
tail -n 50 /var/log/nginx/error.log
```

ข้อมูลเว็บอยู่ใน `/srv/aideploy/app/db.sqlite3` ควรสำรองไฟล์นี้เป็นระยะ
