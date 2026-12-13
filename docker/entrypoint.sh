#!/bin/bash
set -e

: "${CTF_SECRET:?CTF_SECRET must be set}"
export CTF_SECRET

flag() { python3 /opt/generate_flags.py "$1"; }

DEPLOY_PASSWORD="Relaunch2019!"  # fixed/narrative -- discoverable via path traversal to /opt/deploy_credentials.txt, same for every team by design

echo "[*] Initializing Palimpsest Retail -- Build Two (the relaunch)..."

# --- 'deploy' Linux account: the SSH foothold -------------------------
if ! id deploy &>/dev/null; then
    useradd -m -s /bin/bash deploy
fi
echo "deploy:${DEPLOY_PASSWORD}" | chpasswd
mkdir -p /run/sshd

# --- Undocumented Tier-1-style info-disclosure refresher (flag 1) -----
sed -i "s/FLAG1_PLACEHOLDER/$(flag 1)/" /srv/public/staging/release-checklist.txt
chmod -R a+rX /srv/public

# --- Path-traversal targets (flags 5-6) --------------------------------
sed -i "s/FLAG5_PLACEHOLDER/$(flag 5)/" /app/data/staging_notes.txt
chmod a+r /app/data/staging_notes.txt
chmod a+rX /app/invoices /app/invoices/*
mkdir -p /opt
cat << EOF > /opt/deploy_credentials.txt
Leftover from the Build Two migration -- deploy account credentials,
never moved, never rotated.

deploy / ${DEPLOY_PASSWORD}

Flag: $(flag 6)
EOF
chmod a+r /opt/deploy_credentials.txt

# --- deploy's home: SSH foothold (flag 7) + GTFOBins hint (flag 8) ----
HOME_DIR="/home/deploy"
echo "$(flag 7)" > "$HOME_DIR/user.txt"

cat << EOF > "$HOME_DIR/notes.txt"
To-do:
- Actually rotate this password this time.
- Ops gave me passwordless sudo on 'cp' ages ago so I can grab old
  logs for the retention archive without bugging anyone for root.
  Never got around to asking for anything narrower.

Flag 8: $(flag 8)
EOF
chown -R deploy:deploy "$HOME_DIR"
chmod 600 "$HOME_DIR/user.txt"
chmod 644 "$HOME_DIR/notes.txt"

# --- A root-only log, reachable via the 'cp' GTFOBins trick before ----
# --- going for a full root shell (flag 9) -------------------------------
mkdir -p /var/log
cat << EOF > /var/log/palimpsest_ops.log
[ops] Build Two shipped on schedule, nobody decommissioned Build One
[ops] deploy account password unchanged since the migration

Flag 9: $(flag 9)
EOF
chown root:root /var/log/palimpsest_ops.log
chmod 600 /var/log/palimpsest_ops.log

# --- sudoers: deploy may run 'cp' as root, no password ------------------
cat << 'EOF' > /etc/sudoers.d/deploy
deploy ALL=(ALL) NOPASSWD: /usr/bin/cp
EOF
chmod 440 /etc/sudoers.d/deploy

# --- Final root flag (flag 10) ------------------------------------------
mkdir -p /root
echo "$(flag 10)" > /root/root.txt
chmod 600 /root/root.txt

ssh-keygen -A

python3 /app/app.py &

exec /usr/sbin/sshd -D -e
