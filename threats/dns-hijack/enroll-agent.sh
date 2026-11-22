#!/usr/bin/env bash
# installs a wazuh agent on dns-resolver, points it at the manager, and has it
# ship the resolver's json decision log. also installs the custom rules on the
# manager. run from the repo root.
set -euo pipefail
cd "$(dirname "$0")/../.."

AGENT=dns-resolver
MANAGER_IP=10.255.255.21

echo ">> installing wazuh-agent on $AGENT"
incus exec "$AGENT" -- bash -c '
set -e
apt-get install -y -qq gpg curl >/dev/null
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --no-default-keyring \
  --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import && chmod 644 /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" \
  > /etc/apt/sources.list.d/wazuh.list
apt-get update -qq
WAZUH_MANAGER="'"$MANAGER_IP"'" apt-get install -y -qq wazuh-agent
'

echo ">> telling the agent to read the resolver decision log as json"
incus exec "$AGENT" -- bash -c '
grep -q "/var/log/dns-resolver/events.log" /var/ossec/etc/ossec.conf || \
sed -i "s#</ossec_config>#  <localfile>\n    <log_format>json</log_format>\n    <location>/var/log/dns-resolver/events.log</location>\n  </localfile>\n</ossec_config>#" /var/ossec/etc/ossec.conf
systemctl daemon-reload && systemctl enable --now wazuh-agent && systemctl restart wazuh-agent
'

echo ">> installing custom rules on the manager"
incus file push deploy/wazuh/local_rules.xml wazuh-container/var/ossec/etc/rules/local_rules.xml
incus exec wazuh-container -- bash -c 'chown wazuh:wazuh /var/ossec/etc/rules/local_rules.xml && systemctl restart wazuh-manager'

echo "done. trigger a sinkhole, then check alerts on the manager."
