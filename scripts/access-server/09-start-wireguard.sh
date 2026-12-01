#!/usr/bin/env bash
# VM-BATCH-ACCESS, root. Source: guide p23.
set -e
systemctl enable --now wg-quick@wg0
systemctl is-active wg-quick@wg0
wg show
ip -4 address show wg0
ip -4 route show 172.27.240.0/24
