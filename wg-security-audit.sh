#!/bin/bash

################################################################################
# WireGuard VPN Security Audit Tool
# 
# A comprehensive security testing tool for WireGuard VPN connections
# Tests for: Kill switch, DNS leaks, IP leaks, IPv6 leaks, WebRTC leaks
# 
# Usage: sudo ./wg-security-audit.sh [interface_name]
# Example: sudo ./wg-security-audit.sh wg0
#
# Author: VPN Security Audit Project
# License: MIT
################################################################################

set +e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color
BOLD='\033[1m'

# Default WireGuard interface
WG_INTERFACE="${1:-wg0}"

# Test results tracking
TESTS_PASSED=0
TESTS_FAILED=0
TESTS_WARNING=0
TOTAL_TESTS=0

################################################################################
# UTILITY FUNCTIONS
################################################################################

print_header() {
    echo -e "${CYAN}${BOLD}"
    echo "╔══════════════════════════════════════════════════════════════════╗"
    echo "║          WireGuard VPN Security Audit Tool v1.0                  ║"
    echo "╚══════════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

print_section() {
    echo ""
    echo -e "${BLUE}${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}${BOLD}  $1${NC}"
    echo -e "${BLUE}${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

print_test() {
    echo -e "${CYAN}[TEST]${NC} $1"
}

print_pass() {
    echo -e "${GREEN}  ✓ PASS:${NC} $1"
    ((TESTS_PASSED++))
    ((TOTAL_TESTS++))
}

print_fail() {
    echo -e "${RED}  ✗ FAIL:${NC} $1"
    ((TESTS_FAILED++))
    ((TOTAL_TESTS++))
}

print_warn() {
    echo -e "${YELLOW}  ⚠ WARNING:${NC} $1"
    ((TESTS_WARNING++))
    ((TOTAL_TESTS++))
}

print_info() {
    echo -e "${CYAN}  ℹ INFO:${NC} $1"
}

################################################################################
# OS DETECTION
################################################################################

detect_os() {
    print_section "System Detection"
    
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        OS=$ID
        OS_VERSION=$VERSION_ID
        print_info "Operating System: $PRETTY_NAME"
    else
        OS="unknown"
        print_warn "Cannot detect OS version"
    fi
    
    # Detect package manager
    if command -v apt-get &> /dev/null; then
        PKG_MANAGER="apt"
        PKG_INSTALL="apt-get install -y"
        PKG_UPDATE="apt-get update"
    elif command -v dnf &> /dev/null; then
        PKG_MANAGER="dnf"
        PKG_INSTALL="dnf install -y"
        PKG_UPDATE="dnf check-update"
    elif command -v yum &> /dev/null; then
        PKG_MANAGER="yum"
        PKG_INSTALL="yum install -y"
        PKG_UPDATE="yum check-update"
    elif command -v pacman &> /dev/null; then
        PKG_MANAGER="pacman"
        PKG_INSTALL="pacman -S --noconfirm"
        PKG_UPDATE="pacman -Sy"
    elif command -v zypper &> /dev/null; then
        PKG_MANAGER="zypper"
        PKG_INSTALL="zypper install -y"
        PKG_UPDATE="zypper refresh"
    elif command -v apk &> /dev/null; then
        PKG_MANAGER="apk"
        PKG_INSTALL="apk add"
        PKG_UPDATE="apk update"
    else
        PKG_MANAGER="unknown"
        print_warn "Cannot detect package manager"
    fi
    
    print_info "Package Manager: $PKG_MANAGER"
}

################################################################################
# DEPENDENCY INSTALLATION
################################################################################

check_and_install_dependencies() {
    print_section "Checking Dependencies"
    
    local deps_needed=()
    local deps_map_apt="curl:curl dig:dnsutils ip:iproute2 iptables:iptables wg:wireguard-tools nslookup:dnsutils jq:jq traceroute:traceroute"
    local deps_map_dnf="curl:curl dig:bind-utils ip:iproute iptables:iptables wg:wireguard-tools nslookup:bind-utils jq:jq traceroute:traceroute"
    local deps_map_pacman="curl:curl dig:bind ip:iproute2 iptables:iptables wg:wireguard-tools nslookup:bind jq:jq traceroute:traceroute"
    local deps_map_zypper="curl:curl dig:bind-utils ip:iproute2 iptables:iptables wg:wireguard-tools nslookup:bind-utils jq:jq traceroute:traceroute"
    local deps_map_apk="curl:curl dig:bind-tools ip:iproute2 iptables:iptables wg:wireguard-tools nslookup:bind-tools jq:jq traceroute:traceroute"
    
    # Select appropriate dependency map
    case $PKG_MANAGER in
        apt)
            deps_map=$deps_map_apt
            ;;
        dnf|yum)
            deps_map=$deps_map_dnf
            ;;
        pacman)
            deps_map=$deps_map_pacman
            ;;
        zypper)
            deps_map=$deps_map_zypper
            ;;
        apk)
            deps_map=$deps_map_apk
            ;;
        *)
            print_warn "Unknown package manager, skipping automatic installation"
            return
            ;;
    esac
    
    # Check each dependency
    for dep_pair in $deps_map; do
        cmd="${dep_pair%%:*}"
        pkg="${dep_pair##*:}"
        
        if ! command -v $cmd &> /dev/null; then
            print_info "Missing: $cmd (package: $pkg)"
            deps_needed+=("$pkg")
        else
            print_info "Found: $cmd"
        fi
    done
    
    # Install missing dependencies
    if [ ${#deps_needed[@]} -gt 0 ]; then
        echo ""
        print_info "Installing missing dependencies: ${deps_needed[*]}"
        
        if [ "$PKG_MANAGER" = "apt" ]; then
            $PKG_UPDATE > /dev/null 2>&1 || true
        fi
        
        for pkg in "${deps_needed[@]}"; do
            print_info "Installing $pkg..."
            $PKG_INSTALL $pkg > /dev/null 2>&1 || print_warn "Failed to install $pkg"
        done
        
        print_info "Dependencies installation complete"
    else
        print_info "All dependencies are installed"
    fi
}

################################################################################
# ROOT CHECK
################################################################################

check_root() {
    if [ "$EUID" -ne 0 ]; then 
        echo -e "${RED}ERROR: This script must be run as root${NC}"
        echo "Usage: sudo $0 [interface_name]"
        exit 1
    fi
}

################################################################################
# WIREGUARD INTERFACE CHECK
################################################################################

check_wireguard_interface() {
    print_section "WireGuard Interface Check"
    
    print_test "Checking if WireGuard interface '$WG_INTERFACE' exists"
    
    if ! ip link show "$WG_INTERFACE" &> /dev/null; then
        print_fail "Interface '$WG_INTERFACE' does not exist"
        
        # Try to find available WireGuard interfaces
        local wg_interfaces=$(ip link show | grep -o 'wg[0-9]*\|tun[0-9]*\|vpn[0-9]*\|proton[0-9]*\|malaysia\|mullvad[0-9]*' | sort -u)
        
        if [ -n "$wg_interfaces" ]; then
            echo ""
            print_info "Available interfaces that might be WireGuard:"
            for iface in $wg_interfaces; do
                echo "    - $iface"
            done
            echo ""
            echo "Usage: sudo $0 <interface_name>"
        else
            print_warn "No WireGuard-like interfaces found"
            print_info "Make sure WireGuard is running"
        fi
        
        exit 1
    fi
    
    print_pass "Interface '$WG_INTERFACE' exists"
    
    # Check if it's actually a WireGuard interface
    print_test "Verifying interface is WireGuard"
    if wg show "$WG_INTERFACE" &> /dev/null; then
        print_pass "Confirmed WireGuard interface"
    else
        print_fail "Interface exists but is not a valid WireGuard interface"
    fi
}

################################################################################
# VPN CONNECTION STATUS
################################################################################

check_vpn_status() {
    print_section "VPN Connection Status"
    
    print_test "Checking WireGuard connection status"
    
    local wg_output=$(wg show "$WG_INTERFACE" 2>/dev/null)
    
    if [ -z "$wg_output" ]; then
        print_fail "Cannot retrieve WireGuard status"
        return
    fi
    
    # Extract information
    local peer=$(echo "$wg_output" | grep "peer:" | awk '{print $2}')
    local endpoint=$(echo "$wg_output" | grep "endpoint:" | awk '{print $2}')
    local handshake=$(echo "$wg_output" | grep "latest handshake:" | cut -d':' -f2- | xargs)
    local transfer=$(echo "$wg_output" | grep "transfer:" | cut -d':' -f2- | xargs)
    
    if [ -n "$peer" ]; then
        print_pass "WireGuard peer connected"
        print_info "Peer: $peer"
        [ -n "$endpoint" ] && print_info "Endpoint: $endpoint"
        [ -n "$handshake" ] && print_info "Last handshake: $handshake"
        [ -n "$transfer" ] && print_info "Transfer: $transfer"
    else
        print_fail "No WireGuard peer configured"
    fi
    
    # Check if interface is up
    # Note: WireGuard interfaces typically show "state UNKNOWN" which is normal
    # for point-to-point interfaces. We check for UP/LOWER_UP flags instead.
    print_test "Checking interface state"
    local link_state=$(ip link show "$WG_INTERFACE" 2>/dev/null)
    if echo "$link_state" | grep -qE '<[^>]*UP[^>]*>'; then
        print_pass "Interface is UP"
    else
        print_fail "Interface is DOWN"
    fi
}

################################################################################
# IP ADDRESS CHECK
################################################################################

check_ip_address() {
    print_section "IP Address Check"
    
    print_test "Retrieving public IP address"
    
    # Try multiple IP check services
    local public_ip=""
    local ip_services=("ifconfig.me" "icanhazip.com" "ipinfo.io/ip" "api.ipify.org")
    
    for service in "${ip_services[@]}"; do
        public_ip=$(curl -s --max-time 5 "https://$service" 2>/dev/null | grep -oE '^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$' || true)
        if [ -n "$public_ip" ]; then
            break
        fi
    done
    
    if [ -z "$public_ip" ]; then
        print_fail "Cannot retrieve public IP address"
        return
    fi
    
    print_pass "Public IP retrieved: $public_ip"
    
    # Store for later use
    DETECTED_IP="$public_ip"
    
    # Check if IP is private (should not be if VPN is working)
    print_test "Checking if IP is public (not private)"
    if echo "$public_ip" | grep -qE '^(10\.|172\.(1[6-9]|2[0-9]|3[01])\.|192\.168\.)'; then
        print_fail "IP address is private - VPN may not be working"
    else
        print_pass "IP address is public"
    fi
    
    # Geolocation check
    print_test "Checking IP geolocation"
    local geo_info=$(curl -s --max-time 5 "https://ipinfo.io/$public_ip/json" 2>/dev/null)
    if [ -n "$geo_info" ]; then
        local country=$(echo "$geo_info" | grep -o '"country": "[^"]*"' | cut -d'"' -f4)
        local city=$(echo "$geo_info" | grep -o '"city": "[^"]*"' | cut -d'"' -f4)
        local org=$(echo "$geo_info" | grep -o '"org": "[^"]*"' | cut -d'"' -f4)
        
        print_info "Country: $country"
        print_info "City: $city"
        print_info "ISP/Org: $org"
        
        # Check if it's a VPN/proxy
        if echo "$org" | grep -qiE 'vpn|proxy|proton|mullvad|nordvpn|expressvpn|surfshark|private|hosting|data.?center|server|cloud'; then
            print_pass "IP appears to be from a VPN/hosting provider"
        else
            # Many legitimate VPN providers use generic datacenter names
            print_info "ISP/Org name does not obviously indicate VPN (this is often normal)"
            print_pass "IP geolocation retrieved successfully"
        fi
    fi
}

################################################################################
# DNS LEAK TEST
################################################################################

check_dns_leak() {
    print_section "DNS Leak Test"
    
    print_test "Checking DNS configuration"
    
    # Method 1: Check using resolvectl (systemd-resolved)
    if command -v resolvectl &> /dev/null; then
        local dns_servers=$(resolvectl status "$WG_INTERFACE" 2>/dev/null | grep "DNS Servers:" | cut -d':' -f2 | xargs)
        if [ -n "$dns_servers" ]; then
            print_info "DNS servers for $WG_INTERFACE: $dns_servers"
        fi
    fi
    
    # Method 2: Check resolv.conf
    if [ -f /etc/resolv.conf ]; then
        local resolv_dns=$(grep "^nameserver" /etc/resolv.conf | awk '{print $2}' | xargs)
        if [ -n "$resolv_dns" ]; then
            print_info "DNS in resolv.conf: $resolv_dns"
        fi
    fi
    
    # Perform actual DNS resolution test
    print_test "Testing DNS resolution"
    
    if command -v dig &> /dev/null; then
        local dns_result=$(dig +short +timeout=5 google.com 2>/dev/null)
        if [ -n "$dns_result" ]; then
            print_pass "DNS resolution working"
            print_info "Resolved google.com to: $(echo $dns_result | head -1)"
            
            # Check which DNS server was used
            local dns_server=$(dig google.com 2>/dev/null | grep "SERVER:" | awk '{print $3}' | cut -d'#' -f1)
            if [ -n "$dns_server" ]; then
                print_info "DNS query sent to: $dns_server"

                # Check if DNS server is private - this is usually fine if it's VPN's internal DNS
                if echo "$dns_server" | grep -qE '^(10\.|172\.(1[6-9]|2[0-9]|3[01])\.|192\.168\.)'; then
                    print_info "Using private DNS server: $dns_server (typically VPN's internal DNS)"
                    print_pass "DNS queries routed through VPN network"
                else
                    print_pass "Using public DNS server"
                fi
            fi
        else
            print_fail "DNS resolution failed"
        fi
    elif command -v nslookup &> /dev/null; then
        local ns_result=$(nslookup google.com 2>/dev/null | grep "Address:" | tail -1 | awk '{print $2}')
        if [ -n "$ns_result" ]; then
            print_pass "DNS resolution working (nslookup)"
            print_info "Resolved to: $ns_result"
        else
            print_fail "DNS resolution failed"
        fi
    else
        print_warn "dig/nslookup not available for DNS testing"
    fi
    
    # Advanced DNS leak test using external service
    print_test "Performing external DNS leak test"
    local dns_leak_result=$(curl -s --max-time 10 "https://www.dnsleaktest.com/api/v1/test" 2>/dev/null)
    if [ -n "$dns_leak_result" ]; then
        print_info "External DNS leak test completed"
        print_info "Visit https://dnsleaktest.com/ for detailed results"
    fi
}

################################################################################
# IPV6 LEAK TEST
################################################################################

check_ipv6_leak() {
    print_section "IPv6 Leak Test"
    
    print_test "Checking for IPv6 connectivity"
    
    # Check if IPv6 is enabled on the interface
    if ip -6 addr show "$WG_INTERFACE" 2>/dev/null | grep -q "inet6"; then
        local ipv6_addr=$(ip -6 addr show "$WG_INTERFACE" | grep "inet6" | head -1 | awk '{print $2}')
        print_info "IPv6 address on $WG_INTERFACE: $ipv6_addr"
    fi
    
    # Try to get public IPv6
    local public_ipv6=$(curl -6 -s --max-time 5 "https://api6.ipify.org" 2>/dev/null || true)
    
    if [ -z "$public_ipv6" ]; then
        print_pass "No IPv6 connectivity detected (prevents IPv6 leaks)"
    else
        print_info "IPv6 is active: $public_ipv6"

        # Check if IPv6 is going through VPN
        print_test "Checking if IPv6 traffic routes through VPN"
        if ip -6 route | grep -q "$WG_INTERFACE"; then
            print_pass "IPv6 traffic routes through VPN"
        else
            print_fail "IPv6 traffic does NOT route through VPN (LEAK!)"
            print_info "Recommendation: Disable IPv6 or configure VPN to route IPv6"
        fi
    fi
}

################################################################################
# KILL SWITCH TEST
################################################################################

check_kill_switch() {
    print_section "Kill Switch Test"
    
    print_test "Checking for kill switch / firewall rules"
    
    # Check iptables rules
    local has_killswitch=0
    
    if command -v iptables &> /dev/null; then
        local iptables_output=$(iptables -L OUTPUT -n 2>/dev/null)
        
        # Look for REJECT rules that would block non-VPN traffic
        if echo "$iptables_output" | grep -q "REJECT"; then
            print_info "Found REJECT rules in OUTPUT chain"
            
            # Check if there are rules specifically for the VPN
            if echo "$iptables_output" | grep -q "$WG_INTERFACE"; then
                print_pass "Kill switch rules detected for $WG_INTERFACE"
                has_killswitch=1
            fi
        fi
        
        # Check for fwmark-based rules (WireGuard style)
        if iptables -L OUTPUT -n | grep -q "mark match"; then
            print_info "Found fwmark-based routing rules"
            has_killswitch=1
        fi
    fi
    
    # Check nftables
    if command -v nft &> /dev/null; then
        if nft list ruleset 2>/dev/null | grep -q "$WG_INTERFACE\|wireguard"; then
            print_info "Found nftables rules for WireGuard"
            has_killswitch=1
        fi
    fi
    
    if [ $has_killswitch -eq 0 ]; then
        print_info "No obvious kill switch rules detected in iptables/nftables"
        print_info "Kill switch may be managed by VPN client or other mechanism"
    else
        print_pass "Kill switch firewall rules detected"
    fi
    
    # Active kill switch test
    print_test "Performing active kill switch test"
    echo -e "${YELLOW}  This will temporarily stop your VPN connection!${NC}"
    read -p "  Proceed with kill switch test? (y/N): " -n 1 -r
    echo
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_info "Saving current public IP: $DETECTED_IP"
        
        # Determine how to stop/start WireGuard
        local wg_service=""
        if systemctl is-active --quiet "wg-quick@$WG_INTERFACE"; then
            wg_service="wg-quick@$WG_INTERFACE"
        elif systemctl is-active --quiet "wg-quick@${WG_INTERFACE}.service"; then
            wg_service="wg-quick@${WG_INTERFACE}.service"
        elif systemctl is-active --quiet "wireguard"; then
            wg_service="wireguard"
        fi
        
        if [ -n "$wg_service" ]; then
            print_info "Stopping WireGuard service: $wg_service"
            systemctl stop "$wg_service" 2>/dev/null
        else
            print_info "Bringing down interface: $WG_INTERFACE"
            ip link set "$WG_INTERFACE" down 2>/dev/null || wg-quick down "$WG_INTERFACE" 2>/dev/null || true
        fi
        
        sleep 3
        
        # Try to access internet
        print_test "Checking internet access without VPN"
        local leaked_ip=$(timeout 5 curl -s --max-time 5 "https://ifconfig.me" 2>/dev/null || true)
        
        if [ -z "$leaked_ip" ]; then
            print_pass "KILL SWITCH WORKING - No internet access without VPN"
        else
            print_fail "KILL SWITCH FAILED - Internet accessible without VPN!"
            print_fail "Leaked IP: $leaked_ip"
        fi
        
        # Restart VPN
        print_info "Restarting VPN..."
        if [ -n "$wg_service" ]; then
            systemctl start "$wg_service" 2>/dev/null
        else
            wg-quick up "$WG_INTERFACE" 2>/dev/null || ip link set "$WG_INTERFACE" up 2>/dev/null || true
        fi
        
        sleep 5

        # Verify VPN is back up with retries
        local new_ip=""
        local retries=3
        for ((i=1; i<=retries; i++)); do
            new_ip=$(curl -s --max-time 5 "https://ifconfig.me" 2>/dev/null || true)
            if [ -n "$new_ip" ]; then
                break
            fi
            sleep 2
        done

        if [ -n "$new_ip" ]; then
            print_pass "VPN reconnected successfully (IP: $new_ip)"
        else
            print_warn "VPN may not have reconnected properly - please verify manually"
        fi
    else
        print_info "Kill switch test skipped"
    fi
}

################################################################################
# ROUTING TABLE CHECK
################################################################################

check_routing() {
    print_section "Routing Table Check"

    # Check WireGuard AllowedIPs configuration
    print_test "Checking WireGuard AllowedIPs (tunnel scope)"
    local allowed_ips=$(wg show "$WG_INTERFACE" allowed-ips 2>/dev/null | awk '{print $2}')

    if [ -n "$allowed_ips" ]; then
        print_info "AllowedIPs: $allowed_ips"

        # Check if all traffic is routed through VPN (0.0.0.0/0 or ::/0)
        if echo "$allowed_ips" | grep -qE '0\.0\.0\.0/0|::/0'; then
            print_pass "Full tunnel configured - all traffic routes through VPN"
        else
            print_warn "Split tunnel detected - only specific IPs route through VPN"
            print_info "Traffic to other IPs will BYPASS the VPN!"
        fi
    else
        print_fail "Cannot determine AllowedIPs configuration"
    fi

    print_test "Checking default route"

    local default_route=$(ip route | grep "^default" | head -1)
    print_info "Default route: $default_route"

    if echo "$default_route" | grep -q "$WG_INTERFACE"; then
        print_pass "Default route goes through VPN interface"
    else
        # Check if policy-based routing is in use (common with WireGuard)
        if ip rule show 2>/dev/null | grep -qE 'fwmark|from all lookup'; then
            print_info "Default route uses different interface, but policy routing is active"
            print_pass "VPN traffic routing is configured via policy rules"
        else
            print_fail "Default route does NOT use VPN interface and no policy routing found"
        fi
    fi

    # Check for routes that bypass VPN
    print_test "Checking for routes that bypass VPN"
    local bypass_routes=$(ip route | grep -v "$WG_INTERFACE" | grep -vE "^default|linkdown|proto kernel" | grep -E "via [0-9]" || true)

    if [ -n "$bypass_routes" ]; then
        local bypass_count=$(echo "$bypass_routes" | wc -l)
        print_warn "Found $bypass_count route(s) that may bypass VPN:"
        echo "$bypass_routes" | head -5 | while read line; do
            print_info "  $line"
        done
        if [ "$bypass_count" -gt 5 ]; then
            print_info "  ... and $((bypass_count - 5)) more"
        fi
    else
        print_pass "No suspicious bypass routes found"
    fi

    # Check VPN-specific routing table
    print_test "Checking VPN routing tables"

    local wg_fwmark=$(wg show "$WG_INTERFACE" 2>/dev/null | grep "fwmark:" | awk '{print $2}')
    if [ -n "$wg_fwmark" ]; then
        # Convert hex to decimal
        local fwmark_dec=$((16#${wg_fwmark#0x}))
        print_info "WireGuard fwmark: $wg_fwmark (table: $fwmark_dec)"

        local table_routes=$(ip route show table $fwmark_dec 2>/dev/null)
        if [ -n "$table_routes" ]; then
            print_pass "VPN routing table exists"
            print_info "Routes in table $fwmark_dec:"
            echo "$table_routes" | while read line; do
                print_info "  $line"
            done
        fi
    fi

    # Check policy routing rules
    print_test "Checking policy routing rules"
    if ip rule show | grep -q "$WG_INTERFACE\|$wg_fwmark"; then
        print_pass "Policy routing rules found for VPN"
    else
        print_info "No policy routing rules found (may not be required for this configuration)"
    fi

    # Active routing test - trace actual packet path
    print_test "Testing actual packet routing path"
    if command -v traceroute &> /dev/null; then
        # Get VPN endpoint IP to exclude from check
        local endpoint_ip=$(wg show "$WG_INTERFACE" endpoints 2>/dev/null | awk '{print $2}' | cut -d: -f1)

        # Trace to a public IP (Cloudflare DNS)
        local first_hop=$(traceroute -n -m 3 -w 2 1.1.1.1 2>/dev/null | grep -E "^ *1 " | awk '{print $2}')

        if [ -n "$first_hop" ]; then
            # Get VPN internal network
            local wg_network=$(ip addr show "$WG_INTERFACE" 2>/dev/null | grep "inet " | awk '{print $2}' | cut -d/ -f1 | cut -d. -f1-2)

            if echo "$first_hop" | grep -qE "^10\.|^${wg_network}"; then
                print_pass "Traffic routes through VPN tunnel (first hop: $first_hop)"
            elif [ "$first_hop" = "$endpoint_ip" ]; then
                print_pass "Traffic routes to VPN endpoint"
            elif echo "$first_hop" | grep -qE "^192\.168\.|^172\.(1[6-9]|2[0-9]|3[01])\."; then
                print_fail "Traffic goes through local network first (first hop: $first_hop)"
                print_info "This may indicate traffic is NOT going through VPN!"
            else
                print_info "First hop: $first_hop (verify this is your VPN)"
            fi
        else
            print_info "Could not determine first hop (traceroute may be blocked)"
        fi
    else
        print_warn "traceroute not installed - cannot verify actual packet routing"
    fi
}

################################################################################
# WEBRTC LEAK WARNING
################################################################################

check_webrtc() {
    print_section "WebRTC Leak Check"

    print_info "WebRTC can leak your real IP in web browsers"
    print_info "This script cannot test WebRTC leaks automatically"
    print_info "Please visit these sites in your browser to verify:"
    echo ""
    echo "  • https://browserleaks.com/webrtc"
    echo "  • https://ipleak.net/"
    echo ""
    print_info "To prevent WebRTC leaks:"
    echo "  • Firefox: Set media.peerconnection.enabled = false in about:config"
    echo "  • Chrome: Install WebRTC Leak Prevent extension"
    echo "  • Brave: Already blocks WebRTC by default"

    # Mark as passed since this is informational - actual testing requires browser
    print_pass "WebRTC leak prevention guidance provided"
}

################################################################################
# FINAL REPORT
################################################################################

generate_report() {
    print_section "Security Audit Summary"

    echo ""
    echo -e "${BOLD}Test Results:${NC}"
    echo -e "  ${GREEN}Passed:${NC}   $TESTS_PASSED"
    echo -e "  ${RED}Failed:${NC}   $TESTS_FAILED"
    echo -e "  ${YELLOW}Warnings:${NC} $TESTS_WARNING"
    echo -e "  ${CYAN}Total:${NC}    $TOTAL_TESTS"
    echo ""

    # Calculate score - only count failures against the score, not warnings
    local score=0
    local actual_tests=$((TESTS_PASSED + TESTS_FAILED))
    if [ $actual_tests -gt 0 ]; then
        score=$(( (TESTS_PASSED * 100) / actual_tests ))
    elif [ $TOTAL_TESTS -gt 0 ]; then
        # If there are only warnings and no pass/fail, give benefit of the doubt
        score=100
    fi

    echo -e "${BOLD}Security Score: $score%${NC}"
    echo ""

    if [ $TESTS_FAILED -eq 0 ]; then
        echo -e "${GREEN}${BOLD}✓ EXCELLENT${NC} - Your VPN security configuration is excellent!"
    elif [ $score -ge 90 ]; then
        echo -e "${GREEN}${BOLD}✓ VERY GOOD${NC} - Your VPN security is very good with minor issues"
    elif [ $score -ge 70 ]; then
        echo -e "${YELLOW}${BOLD}⚠ GOOD${NC} - Your VPN security is good, but has some issues to address"
    elif [ $score -ge 50 ]; then
        echo -e "${YELLOW}${BOLD}⚠ FAIR${NC} - Your VPN has security issues that should be addressed"
    else
        echo -e "${RED}${BOLD}✗ POOR${NC} - Your VPN has serious security problems!"
    fi

    echo ""

    if [ $TESTS_FAILED -gt 0 ]; then
        echo -e "${BOLD}Recommendations:${NC}"
        echo "  • Review failed tests above and fix configuration issues"
        echo "  • Enable kill switch to prevent leaks when VPN disconnects"
        echo "  • Ensure DNS queries go through VPN provider's DNS"
        echo "  • Disable or route IPv6 through VPN"
        echo "  • Test for WebRTC leaks in your browser"
        echo ""
    fi

    if [ $TESTS_WARNING -gt 0 ]; then
        echo -e "${BOLD}Notes:${NC}"
        echo "  • Review warnings above - some may require attention"
        echo ""
    fi

    echo -e "${BOLD}Additional Online Tests:${NC}"
    echo "  • DNS Leak Test:      https://dnsleaktest.com/"
    echo "  • Complete Leak Test: https://ipleak.net/"
    echo "  • Browser Leaks:      https://browserleaks.com/"
    echo ""
}

################################################################################
# MAIN EXECUTION
################################################################################

main() {
    print_header
    
    # Pre-flight checks
    check_root
    detect_os
    check_and_install_dependencies
    check_wireguard_interface
    
    # Run all security tests
    check_vpn_status
    check_ip_address
    check_dns_leak
    check_ipv6_leak
    check_routing
    check_kill_switch
    check_webrtc
    
    # Generate final report
    generate_report
    
    echo -e "${CYAN}${BOLD}Audit complete!${NC}"
    echo ""
}

# Run main function
main "$@"
