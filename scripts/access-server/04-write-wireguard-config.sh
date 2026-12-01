#!/usr/bin/env bash
# VM-BATCH-ACCESS, root. Writes server configuration; does not start the tunnel.
set -e
CLIENT_PUBLIC_KEY='PASTE-WINDOWS-PUBLIC-KEY-HERE'
export CLIENT_PUBLIC_KEY
bash <<'BASH'
set -eu
[ "$CLIENT_PUBLIC_KEY" != 'PASTE-WINDOWS-PUBLIC-KEY-HERE' ]
umask 077
wg pubkey < /etc/wireguard/server.key > /dev/null
SERVER_PRIVATE_KEY=$(cat /etc/wireguard/server.key)
cat > /etc/wireguard/wg0.conf <<EOF
[Interface]
Address = 172.27.240.1/24
ListenPort = 51820
PrivateKey = $SERVER_PRIVATE_KEY
MTU = 1380

[Peer]
PublicKey = $CLIENT_PUBLIC_KEY
AllowedIPs = 172.27.240.2/32
EOF
chmod 600 /etc/wireguard/wg0.conf
BASH
mkdir -p /etc/systemd/system/wg-quick@wg0.service.d
cat > /etc/systemd/system/wg-quick@wg0.service.d/order.conf <<'EOF'
[Unit]
Requires=nftables.service
After=nftables.service
EOF
systemctl daemon-reload
