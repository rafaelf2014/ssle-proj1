#!/usr/bin/env bash
# stands up the single-node Wazuh SIEM (manager + indexer + dashboard) in its own box
# run from the host. the indexer (opensearch) is the heavy part, see notes below
set -euo pipefail

IP=10.255.255.21

# the opensearch indexer needs this on the host kernel (containers share it)
echo 'vm.max_map_count=262144' | sudo tee /etc/sysctl.d/99-wazuh.conf >/dev/null
sudo sysctl -w vm.max_map_count=262144

if ! incus info wazuh-container >/dev/null 2>&1; then
	incus init images:ubuntu/22.04 wazuh-container
	incus config device override wazuh-container eth0 ipv4.address="$IP"
	incus start wazuh-container
	sleep 8
fi

# IMPORTANT: give the indexer the cpu to itself during install. with k3s +
# prometheus running hot the jvm startup overran systemd's start timeout and the
# installer rolled everything back. stop the rest of the lab first, restart after.
#   incus stop k3s-master k3s-node1 docker prometheus-container

incus exec wazuh-container -- bash -c '
set -e
apt-get update -qq && apt-get install -y -qq curl
cd /root
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
chmod +x wazuh-install.sh
./wazuh-install.sh -a -i
'

echo "done. admin password is in the installer output and in"
echo "/root/wazuh-install-files.tar (wazuh-passwords.txt). save it to .secrets/."
echo "dashboard: https://$IP/"
