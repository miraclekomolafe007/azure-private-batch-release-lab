#!/usr/bin/env bash
# VM-BATCH-ACCESS, root. Run 08 in a SEPARATE invocation afterward.
# On retry use a fresh timer unit name consistently in both scripts.
set -e
nft -c -f /etc/nftables.conf
systemd-run --unit=batch-fw-rollback --on-active=5m /usr/local/sbin/batch-fw-rollback
systemctl enable nftables
systemctl restart nftables
systemctl is-active nftables
nft list tables
