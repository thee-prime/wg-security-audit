# WireGuard VPN Security Audit Tool

A comprehensive, cross-platform security testing tool for WireGuard VPN connections. This tool automatically detects your Linux distribution, installs necessary dependencies, and performs extensive security audits on your VPN connection.

## Features

✅ **Automatic OS Detection** - Works on all major Linux distributions  
✅ **Dependency Auto-Install** - Automatically installs required tools (curl, dig, iptables, etc.)  
✅ **Kill Switch Testing** - Verifies your VPN has a working kill switch  
✅ **DNS Leak Detection** - Checks for DNS leaks and configuration issues  
✅ **IP Leak Detection** - Verifies your real IP is hidden  
✅ **IPv6 Leak Detection** - Checks for IPv6 leaks  
✅ **Routing Verification** - Ensures all traffic routes through VPN  
✅ **WebRTC Warning** - Provides instructions for browser-based leak testing  
✅ **Comprehensive Reporting** - Generates security score and recommendations

## Supported Linux Distributions

- **Debian/Ubuntu** (apt)
- **Fedora/RHEL/CentOS** (dnf/yum)
- **Arch Linux** (pacman)
- **openSUSE** (zypper)
- **Alpine Linux** (apk)
- Any systemd-based Linux distribution

## Requirements

- Root/sudo access
- Active WireGuard VPN connection
- Internet connectivity

## Installation

### Download the script:

```bash
# Option 1: Using curl
curl -O https://raw.githubusercontent.com/thee-prime/wg-security-audit/main/wg-security-audit.sh

# Option 2: Using wget
wget https://raw.githubusercontent.com/thee-prime/wg-security-audit/main/wg-security-audit.sh
```

### Make it executable:

```bash
chmod +x wg-security-audit.sh
```

## Usage

### Basic usage (auto-detects common interface names):

```bash
sudo ./wg-security-audit.sh
```

### Specify WireGuard interface:

```bash
sudo ./wg-security-audit.sh wg0
sudo ./wg-security-audit.sh malaysia
sudo ./wg-security-audit.sh proton0
```

### Find your WireGuard interface:

```bash
# List all network interfaces
ip link show

# Or check WireGuard specifically
sudo wg show
```

## What It Tests

### 1. **VPN Connection Status**

- Verifies WireGuard interface exists
- Checks peer connection
- Validates handshake and data transfer

### 2. **Public IP Address**

- Retrieves your current public IP
- Verifies IP is not private
- Performs geolocation check
- Confirms IP is from VPN provider

### 3. **DNS Leak Test**

- Checks DNS configuration
- Verifies DNS queries use VPN DNS
- Tests actual DNS resolution
- Detects private DNS servers (leaks)

### 4. **IPv6 Leak Test**

- Checks for IPv6 connectivity
- Verifies IPv6 routes through VPN
- Warns about potential IPv6 leaks

### 5. **Kill Switch Test**

- Checks for firewall rules
- **Optional Active Test**: Temporarily disconnects VPN to verify kill switch
- Ensures no internet access without VPN

### 6. **Routing Verification**

- Checks default route
- Verifies VPN-specific routing tables
- Validates policy routing rules

### 7. **WebRTC Warning**

- Provides browser leak testing resources
- Gives mitigation instructions

## Example Output

```
╔══════════════════════════════════════════════════════════════════╗
║          WireGuard VPN Security Audit Tool v1.0                  ║
╚══════════════════════════════════════════════════════════════════╝

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  System Detection
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  ℹ INFO: Operating System: Ubuntu 24.04 LTS
  ℹ INFO: Package Manager: apt

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  VPN Connection Status
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[TEST] Checking WireGuard connection status
  ✓ PASS: WireGuard peer connected
  ℹ INFO: Endpoint: 45.83.126.1:51820
  ✓ PASS: Interface is UP

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  IP Address Check
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
[TEST] Retrieving public IP address
  ✓ PASS: Public IP retrieved: 45.83.126.11
  ✓ PASS: IP appears to be from a VPN provider

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  Security Audit Summary
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Test Results:
  Passed:   15
  Failed:   0
  Warnings: 2
  Total:    17

Security Score: 88%

✓ EXCELLENT - Your VPN security is excellent!
```

## Interpreting Results

### Security Scores

- **90-100%**: ✓ EXCELLENT - Your VPN is properly secured
- **70-89%**: ⚠ GOOD - Minor issues, mostly warnings
- **50-69%**: ⚠ FAIR - Security issues need attention
- **Below 50%**: ✗ POOR - Serious security problems

### Common Issues and Fixes

#### DNS Leak Detected

**Problem**: Your DNS queries go through your ISP instead of VPN

**Fix**:

```bash
# Add to WireGuard config
DNS = 10.2.0.1  # Use your VPN provider's DNS

# Or force DNS
sudo resolvectl dns wg0 10.2.0.1
```

#### No Kill Switch

**Problem**: Internet works when VPN disconnects

**Fix** (add to WireGuard config):

```ini
[Interface]
PostUp = iptables -I OUTPUT ! -o %i -m mark ! --mark $(wg show %i fwmark) -m addrtype ! --dst-type LOCAL -j REJECT
PreDown = iptables -D OUTPUT ! -o %i -m mark ! --mark $(wg show %i fwmark) -m addrtype ! --dst-type LOCAL -j REJECT
```

#### IPv6 Leak

**Problem**: IPv6 traffic bypasses VPN

**Fix**:

```bash
# Option 1: Disable IPv6
sudo sysctl -w net.ipv6.conf.all.disable_ipv6=1

# Option 2: Route IPv6 through VPN (add to WireGuard config)
AllowedIPs = 0.0.0.0/0, ::/0
```

## Dependencies

The script will automatically install these if missing:

- `curl` - For IP and leak tests
- `dig` or `nslookup` - For DNS testing
- `ip` - For interface and routing checks
- `iptables` - For firewall rule checks
- `wg` (wireguard-tools) - For WireGuard management
- `jq` - For JSON parsing (optional)

## Advanced Usage

### Run without kill switch test (non-interactive):

```bash
# The script will skip the active kill switch test if you press 'n'
sudo ./wg-security-audit.sh wg0
```

### Save results to file:

```bash
sudo ./wg-security-audit.sh wg0 | tee vpn-audit-$(date +%Y%m%d).log
```

### Run as cron job (monitoring):

```bash
# Add to crontab to run daily
0 2 * * * /path/to/wg-security-audit.sh wg0 >> /var/log/vpn-audit.log 2>&1
```

## Troubleshooting

### "Interface does not exist" error

```bash
# List all interfaces
ip link show

# Check WireGuard status
sudo wg show

# Use correct interface name
sudo ./wg-security-audit.sh <your-interface-name>
```

### "Cannot retrieve public IP"

- Check internet connectivity
- Verify VPN is connected: `sudo wg show`
- Try manual IP check: `curl ifconfig.me`

### Dependencies won't install

- Update package manager: `sudo apt update` (Ubuntu) or `sudo pacman -Sy` (Arch)
- Install manually: `sudo apt install curl dnsutils iproute2 iptables wireguard-tools`

## Privacy & Security

This script:

- ✅ Runs locally on your machine
- ✅ Only connects to public IP/DNS check services
- ✅ Does NOT send data to third parties
- ✅ Does NOT log your VPN credentials
- ✅ Open source - audit the code yourself

## Contributing

Contributions welcome! Areas for improvement:

- Additional VPN provider detection
- More comprehensive DNS leak tests
- Browser automation for WebRTC tests
- GUI version
- More detailed firewall rule analysis

## License

MIT License - Free to use, modify, and distribute

## Support

- **Issues**: [GitHub Issues](https://github.com/thee-prime/wg-security-audit/issues)
- **Discussions**: [GitHub Discussions](https://github.com/thee-prime/wg-security-audit/discussions)

## Additional Resources

### Online Leak Testing Sites

- DNS Leak Test: https://dnsleaktest.com/
- IP Leak Test: https://ipleak.net/
- Browser Leaks: https://browserleaks.com/
- WebRTC Leak: https://browserleaks.com/webrtc

### VPN Security Guides

- WireGuard Official: https://www.wireguard.com/
- ProtonVPN Guide: https://protonvpn.com/support/
- Privacy Tools: https://www.privacytools.io/

## Changelog

### v1.0 (2026-02-06)

- Initial release
- Cross-platform Linux support
- Automatic dependency installation
- Comprehensive security testing
- Kill switch verification
- DNS leak detection
- IPv6 leak detection
- Routing verification
- Security score calculation

---

**Remember**: This tool tests your VPN security, but always practice defense in depth:

- Use HTTPS websites
- Enable browser privacy features
- Keep software updated
- Use strong passwords
