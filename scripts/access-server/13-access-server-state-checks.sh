#!/usr/bin/env bash
# VM-BATCH-ACCESS, root. Read-only checks, not a configuration script.
date -u
hostname
systemctl is-active nftables wg-quick@wg0 dnsmasq
systemctl is-enabled nftables wg-quick@wg0 dnsmasq
sysctl net.ipv4.ip_forward
ip -4 address show wg0
wg show wg0
nft list table inet batch_filter
nft list chain ip batch_nat postrouting
dig +time=2 +tries=1 @172.27.240.1 batchstorage007.blob.core.windows.net A +short
