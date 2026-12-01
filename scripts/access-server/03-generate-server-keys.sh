#!/usr/bin/env bash
# VM-BATCH-ACCESS, root. Prints only the PUBLIC key.
set -e
install -d -m 700 /etc/wireguard
umask 077
if [ -e /etc/wireguard/server.key ]; then
    echo "Existing private key retained."
else
    wg genkey > /etc/wireguard/server.key
fi
wg pubkey < /etc/wireguard/server.key > /etc/wireguard/server.pub
chmod 600 /etc/wireguard/server.key /etc/wireguard/server.pub
echo "Server PUBLIC key:"
cat /etc/wireguard/server.pub
