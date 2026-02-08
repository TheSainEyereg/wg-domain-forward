#!/bin/bash

# Script to configure WireGuard for CIDR routing and DNS forwarding to access local network domains.
# Usage: ./configure_wireguard.sh <config_file> <local_cidr> <local_dns_ip> [vpn_server_endpoint] [client_private_key] [server_public_key]
#
# - config_file: Path to the WireGuard config file (e.g., /etc/wireguard/wg0.conf). If it doesn't exist, a new one will be created.
# - local_cidr: The CIDR block of the local network (e.g., 192.168.1.0/24).
# - local_dns_ip: The IP of the local DNS server (e.g., 192.168.1.1).
# - vpn_server_endpoint: Optional - The endpoint of the VPN server (e.g., vpn.example.com:51820). Required for new configs.
# - client_private_key: Optional - The client's private key. Required for new configs. Generate with 'wg genkey'.
# - server_public_key: Optional - The server's public key. Required for new configs.
#
# This script assumes a basic client-side setup. It sets AllowedIPs to route traffic to the local CIDR via the VPN,
# and configures DNS to use the local DNS server, ensuring DNS queries for local domains are forwarded through the VPN.
# Run with sudo if modifying system files like /etc/wireguard/wg0.conf.
# After running, bring up the interface with 'wg-quick up wg0' (assuming config is wg0.conf).

if [ "$#" -lt 3 ]; then
    echo "Usage: $0 <config_file> <local_cidr> <local_dns_ip> [vpn_server_endpoint] [client_private_key] [server_public_key]"
    exit 1
fi

CONFIG_FILE="$1"
LOCAL_CIDR="$2"
LOCAL_DNS_IP="$3"
VPN_ENDPOINT="${4:-}"
CLIENT_PRIVKEY="${5:-}"
SERVER_PUBKEY="${6:-}"

# If config doesn't exist, create a new one with basic template
if [ ! -f "$CONFIG_FILE" ]; then
    if [ -z "$VPN_ENDPOINT" ] || [ -z "$CLIENT_PRIVKEY" ] || [ -z "$SERVER_PUBKEY" ]; then
        echo "Error: For new configs, provide vpn_server_endpoint, client_private_key, and server_public_key."
        exit 1
    fi

    cat << EOF > "$CONFIG_FILE"
[Interface]
Address = 10.0.0.2/32
PrivateKey = $CLIENT_PRIVKEY
DNS = $LOCAL_DNS_IP

[Peer]
PublicKey = $SERVER_PUBKEY
AllowedIPs = 10.0.0.1/32, $LOCAL_CIDR
Endpoint = $VPN_ENDPOINT
PersistentKeepalive = 25
EOF
    echo "New config created at $CONFIG_FILE with CIDR routing and DNS forwarding."
    exit 0
fi

# For existing config: Modify or add DNS in [Interface] and append LOCAL_CIDR to AllowedIPs in [Peer]

# Add or update DNS in [Interface]
if grep -q "^DNS =" "$CONFIG_FILE"; then
    sed -i "s/^DNS =.*/DNS = $LOCAL_DNS_IP/" "$CONFIG_FILE"
else
    sed -i "/^\[Interface\]/a DNS = $LOCAL_DNS_IP" "$CONFIG_FILE"
fi

# Append LOCAL_CIDR to AllowedIPs if not already present
if grep -q "^AllowedIPs =" "$CONFIG_FILE"; then
    if ! grep -q "$LOCAL_CIDR" "$CONFIG_FILE"; then
        sed -i "s/^AllowedIPs = \(.*\)/AllowedIPs = \1, $LOCAL_CIDR/" "$CONFIG_FILE"
    fi
else
    sed -i "/^\[Peer\]/a AllowedIPs = $LOCAL_CIDR" "$CONFIG_FILE"
fi

echo "Config updated at $CONFIG_FILE with CIDR routing to $LOCAL_CIDR and DNS forwarding to $LOCAL_DNS_IP."
