#!/usr/bin/env bash
# VM-BATCH-ACCESS, Azure Run Command (root). Source: guide p20.
set -e
export DEBIAN_FRONTEND=noninteractive
export NEEDRESTART_MODE=a
apt-get update
apt-get install -y wireguard dnsmasq nftables dnsutils tcpdump
systemctl stop dnsmasq
ufw status
nft list ruleset
