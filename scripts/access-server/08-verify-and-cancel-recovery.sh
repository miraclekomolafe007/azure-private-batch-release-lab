#!/usr/bin/env bash
# VM-BATCH-ACCESS, root. Separate Run Command proves management still works.
set -e
nft list table ip security >/dev/null
nft list table inet batch_filter >/dev/null
nft list table ip batch_nat >/dev/null
systemctl is-active nftables
systemctl stop batch-fw-rollback.timer
echo "Management path works; Azure and lab tables retained."
