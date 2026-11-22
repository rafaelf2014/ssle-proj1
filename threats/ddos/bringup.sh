#!/usr/bin/env bash
# stands up the DDoS scenario: a capped apache target, two ab load clients,
# node + blackbox exporters wired into prometheus, and a wazuh agent on the
# target. run from the repo root. caps are applied by attack.sh, not here.
set -euo pipefail
cd "$(dirname "$0")/../.."

VICTIM_IP=10.255.255.22
A_IP=10.255.255.28
B_IP=10.255.255.29
WAZUH_IP=10.255.255.21

incus start prometheus-container 2>/dev/null || true

launch() { # name ip
	if incus info "$1" >/dev/null 2>&1; then echo "   $1 exists"; return; fi
	incus init images:debian/trixie "$1"
	incus config device override "$1" eth0 ipv4.address="$2"
	incus start "$1"
}

echo ">> launching"
launch apache-victim "$VICTIM_IP"
launch load-client-a "$A_IP"
launch load-client-b "$B_IP"
sleep 6
for c in apache-victim load-client-a load-client-b; do
	incus exec "$c" -- bash -c 'rm -f /etc/resolv.conf; echo "nameserver 10.255.255.1" > /etc/resolv.conf'
done

echo ">> apache-victim: apache + page + node_exporter + nftables (rule staged, applied by response.sh)"
incus exec apache-victim -- bash -c 'apt-get update -qq && apt-get install -y -qq apache2 prometheus-node-exporter nftables curl'
incus file push threats/ddos/index.html apache-victim/var/www/html/index.html
incus file push threats/ddos/ratelimit.nft apache-victim/etc/nftables-ratelimit.nft
incus exec apache-victim -- bash -c '
	systemctl restart apache2
	systemctl enable --now prometheus-node-exporter'

echo ">> apache-victim: wazuh agent + feed access.log"
incus exec apache-victim -- bash -c '
set -e
apt-get install -y -qq gpg curl >/dev/null
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --no-default-keyring \
  --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import && chmod 644 /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" > /etc/apt/sources.list.d/wazuh.list
apt-get update -qq
WAZUH_MANAGER="'"$WAZUH_IP"'" apt-get install -y -qq wazuh-agent
grep -q "/var/log/apache2/access.log" /var/ossec/etc/ossec.conf || \
sed -i "s#</ossec_config>#  <localfile>\n    <log_format>syslog</log_format>\n    <location>/var/log/apache2/access.log</location>\n  </localfile>\n</ossec_config>#" /var/ossec/etc/ossec.conf
systemctl daemon-reload && systemctl enable --now wazuh-agent && systemctl restart wazuh-agent'

echo ">> load clients: ab"
for c in load-client-a load-client-b; do
	incus exec "$c" -- bash -c 'apt-get update -qq && apt-get install -y -qq apache2-utils curl'
done

echo ">> prometheus: blackbox exporter + updated config + ddos rules"
incus exec prometheus-container -- bash -c 'apt-get update -qq && apt-get install -y -qq prometheus-blackbox-exporter && systemctl enable --now prometheus-blackbox-exporter'
incus file push deploy/prometheus/prometheus.yml prometheus-container/etc/prometheus/prometheus.yml
incus file push deploy/prometheus/rules/ddos.yml prometheus-container/etc/prometheus/rules/ddos.yml
incus exec prometheus-container -- bash -c 'chown -R prometheus:prometheus /etc/prometheus; promtool check config /etc/prometheus/prometheus.yml && (systemctl reload prometheus || systemctl restart prometheus)'

echo "done. victim=$VICTIM_IP clients=$A_IP,$B_IP"
