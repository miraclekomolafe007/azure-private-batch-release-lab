#!/usr/bin/env bash
# VM-BATCH-ACCESS, root. Preserves unrelated firewall tables.
set -e
cat > /usr/local/sbin/batch-fw-rollback <<'SH'
#!/bin/sh
if /usr/sbin/nft list table inet batch_filter >/dev/null 2>&1; then
    /usr/sbin/nft delete table inet batch_filter
fi
if /usr/sbin/nft list table ip batch_nat >/dev/null 2>&1; then
    /usr/sbin/nft delete table ip batch_nat
fi
SH
chmod 700 /usr/local/sbin/batch-fw-rollback
mkdir -p /etc/systemd/system/nftables.service.d
cat > /etc/systemd/system/nftables.service.d/batch.conf <<'EOF'
[Service]
ExecStop=
ExecStop=/usr/local/sbin/batch-fw-rollback
EOF
systemctl daemon-reload
systemctl cat nftables
