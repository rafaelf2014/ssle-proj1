#!/usr/bin/env bash
# install + start a wazuh agent in a container, pointed at the manager
# usage: wazuh-agent-install.sh <container> <manager-ip>
set -euo pipefail

C=$1
MGR=$2

incus exec "$C" -- bash -c '
set -e
apt-get update -qq
apt-get install -y -qq gpg curl >/dev/null
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | gpg --no-default-keyring \
  --keyring gnupg-ring:/usr/share/keyrings/wazuh.gpg --import && chmod 644 /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" \
  > /etc/apt/sources.list.d/wazuh.list
apt-get update -qq
WAZUH_MANAGER="'"$MGR"'" apt-get install -y -qq wazuh-agent
systemctl daemon-reload && systemctl enable --now wazuh-agent
'
