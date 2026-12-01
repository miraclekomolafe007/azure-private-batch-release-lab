#!/usr/bin/env bash
# VM-BATCH-ACCESS, root. Writes and syntax-checks; does not apply rules.
set -e
umask 077
nft list ruleset > /root/nft-before-batch.nft
cat > /etc/nftables.conf <<'NFT'
#!/usr/sbin/nft -f
# Preserve Azure/agent tables; replace only the lab tables.
table inet batch_filter {}
flush table inet batch_filter
table ip batch_nat {}
flush table ip batch_nat

table inet batch_filter {
  chain input {
    type filter hook input priority 0; policy drop;
    iifname "lo" accept
    ct state established,related accept
    udp sport 67 udp dport 68 accept
    tcp dport 22 accept
    udp dport 51820 accept
    iifname "wg0" ip saddr 172.27.240.2 udp dport 53 accept
    iifname "wg0" ip saddr 172.27.240.2 tcp dport 53 accept
    iifname "wg0" ip saddr 172.27.240.2 icmp type echo-request accept
  }
  chain forward {
    type filter hook forward priority 0; policy drop;
    ct state established,related accept
    iifname "wg0" ip saddr 172.27.240.2 ip daddr 10.20.2.4 tcp dport 443 counter accept
    iifname "wg0" ip saddr 172.27.240.2 ip daddr {10.20.1.4, 10.30.1.4} tcp dport 22 counter accept
  }
  chain output {
    type filter hook output priority 0; policy accept;
  }
}
table ip batch_nat {
  chain postrouting {
    type nat hook postrouting priority srcnat; policy accept;
    ip saddr 172.27.240.2 ip daddr 10.20.2.4 tcp dport 443 counter snat to 10.10.2.4
  }
}
NFT
nft -c -f /etc/nftables.conf
