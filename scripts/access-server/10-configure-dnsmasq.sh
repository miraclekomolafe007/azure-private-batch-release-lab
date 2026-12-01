#!/usr/bin/env bash
# VM-BATCH-ACCESS, root. Source: guide p24. See later startup repair in 12.
set -e
if [ ! -e /etc/dnsmasq.conf.before-batch ]; then
    cp /etc/dnsmasq.conf /etc/dnsmasq.conf.before-batch
fi
cat > /etc/dnsmasq.conf <<'DNS'
port=53
listen-address=172.27.240.1
bind-dynamic
no-resolv
server=168.63.129.16
cache-size=1000
domain-needed
DNS
mkdir -p /etc/systemd/system/dnsmasq.service.d
cat > /etc/systemd/system/dnsmasq.service.d/order.conf <<'EOF'
[Unit]
Requires=wg-quick@wg0.service
After=wg-quick@wg0.service
EOF
systemctl daemon-reload
dnsmasq --test
systemctl enable dnsmasq
systemctl restart dnsmasq
systemctl is-active dnsmasq
ss -lntup | grep ':53'
dig @168.63.129.16 batchstorage007.blob.core.windows.net A
dig @172.27.240.1 batchstorage007.blob.core.windows.net A
