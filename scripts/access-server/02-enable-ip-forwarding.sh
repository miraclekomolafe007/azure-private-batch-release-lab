#!/usr/bin/env bash
# VM-BATCH-ACCESS, root. Azure NIC IP forwarding was enabled separately.
set -e
printf 'net.ipv4.ip_forward=1\n' > /etc/sysctl.d/99-batch-routing.conf
sysctl -p /etc/sysctl.d/99-batch-routing.conf
ip -4 address
ip -4 route
