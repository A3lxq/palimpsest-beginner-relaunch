#!/usr/bin/env bash
# remote-provision.sh — runs INSIDE the guest (invoked by provision.sh
# over SSH as ctfbuilder, with sudo). Native build: real Python3 +
# venv + Flask + openssh-server, no Docker anywhere -- a direct
# translation of this same box's own docker/entrypoint.sh (see
# docker/). Idempotent.
#
# Flags are STATIC (same convention as every other VM-distributed
# box): derived once from a fixed release secret at provisioning time,
# baked into this image -- not per-deployment-secret like the Docker
# build. Reuses the box's own real flags/generate_flags.py verbatim
# (scp'd in by provision.sh), so there's exactly one place the HMAC
# formula lives, not two.
set -euo pipefail

: "${RELEASE_SECRET:?RELEASE_SECRET must be passed in (never hardcode it here -- this script is public)}"
export CTF_SECRET="$RELEASE_SECRET"
DEPLOY_PASSWORD="Relaunch2019!"  # fixed/narrative, matches the Docker build exactly

flag() { python3 /tmp/generate_flags.py "$1"; }

echo "[*] Initializing Palimpsest Retail -- Build Two (the relaunch)..."

echo "== Python venv + Flask =="
sudo python3 -m venv /opt/venv
sudo /opt/venv/bin/pip install --quiet flask==3.0.3

echo "== 'deploy' Linux account: the SSH foothold =="
sudo id -u deploy >/dev/null 2>&1 || sudo useradd -m -s /bin/bash deploy
echo "deploy:${DEPLOY_PASSWORD}" | sudo chpasswd

echo "== App source =="
sudo mkdir -p /opt/app/templates
sudo cp /tmp/app-src/app.py /opt/app/app.py
sudo cp /tmp/app-src/templates/*.html /opt/app/templates/
sudo cp /tmp/generate_flags.py /opt/generate_flags.py

echo "== Undocumented info-disclosure refresher (flag 1) =="
sudo mkdir -p /srv/public/staging
sudo cp /tmp/public-seed/staging/release-checklist.txt /srv/public/staging/release-checklist.txt
sudo sed -i "s/FLAG1_PLACEHOLDER/$(flag 1)/" /srv/public/staging/release-checklist.txt
sudo chmod -R a+rX /srv/public

echo "== Invoices + path-traversal targets (flags 5-6) =="
sudo mkdir -p /app/invoices /app/data
sudo cp /tmp/invoices/*.txt /app/invoices/
sudo cp /tmp/public-seed/staging_notes.txt /app/data/staging_notes.txt
sudo sed -i "s/FLAG5_PLACEHOLDER/$(flag 5)/" /app/data/staging_notes.txt
sudo chmod a+r /app/data/staging_notes.txt
sudo chmod a+rX /app/invoices /app/invoices/*
sudo mkdir -p /opt
sudo tee /opt/deploy_credentials.txt >/dev/null <<EOF
Leftover from the Build Two migration -- deploy account credentials,
never moved, never rotated.

deploy / ${DEPLOY_PASSWORD}

Flag: $(flag 6)
EOF
sudo chmod a+r /opt/deploy_credentials.txt

echo "== deploy's home: SSH foothold (flag 7) + GTFOBins hint (flag 8) =="
HOME_DIR="/home/deploy"
echo "$(flag 7)" | sudo tee "$HOME_DIR/user.txt" >/dev/null

sudo tee "$HOME_DIR/notes.txt" >/dev/null <<EOF
To-do:
- Actually rotate this password this time.
- Ops gave me passwordless sudo on 'cp' ages ago so I can grab old
  logs for the retention archive without bugging anyone for root.
  Never got around to asking for anything narrower.

Flag 8: $(flag 8)
EOF
sudo chown -R deploy:deploy "$HOME_DIR"
sudo chmod 600 "$HOME_DIR/user.txt"
sudo chmod 644 "$HOME_DIR/notes.txt"

echo "== Root-only log, reachable via the 'cp' GTFOBins trick (flag 9) =="
sudo tee /var/log/palimpsest_ops.log >/dev/null <<EOF
[ops] Build Two shipped on schedule, nobody decommissioned Build One
[ops] deploy account password unchanged since the migration

Flag 9: $(flag 9)
EOF
sudo chown root:root /var/log/palimpsest_ops.log
sudo chmod 600 /var/log/palimpsest_ops.log

echo "== sudoers: deploy may run 'cp' as root, no password =="
sudo tee /etc/sudoers.d/deploy >/dev/null <<'EOF'
deploy ALL=(ALL) NOPASSWD: /usr/bin/cp
EOF
sudo chmod 440 /etc/sudoers.d/deploy

echo "== Final root flag (flag 10) =="
echo "$(flag 10)" | sudo tee /root/root.txt >/dev/null
sudo chmod 600 /root/root.txt

echo "== Enabling SSH password auth for deploy only (everyone else stays key-only) =="
sudo tee /etc/ssh/sshd_config.d/90-deploy-password-auth.conf >/dev/null <<'EOF'
Match User deploy
    PasswordAuthentication yes
EOF
sudo chmod 644 /etc/ssh/sshd_config.d/90-deploy-password-auth.conf
sudo sshd -t

echo "== Web app: systemd service =="
sudo tee /etc/systemd/system/palimpsest-web.service >/dev/null <<EOF
[Unit]
Description=Palimpsest Retail Build Two web app
After=network.target

[Service]
Environment=CTF_SECRET=$RELEASE_SECRET
ExecStart=/opt/venv/bin/python3 /opt/app/app.py
WorkingDirectory=/opt/app
Restart=always

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now palimpsest-web.service

echo "== Restarting ssh to pick up the password-auth config =="
sudo pkill -9 -f 'sshd: /usr/sbin/sshd -D \[listener\]' 2>/dev/null || true
sleep 1
sudo systemctl restart ssh
sudo systemctl enable ssh

echo "Provisioning complete."
