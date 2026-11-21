#!/usr/bin/env bash
set -euo pipefail

# Récupération des arguments transmis par Vagrant
NODE_NAME="$1"
SUBNET_PREFIX="$2"
START_IP="$3"
NODE_COUNT="$4"
ROOT_PASSWORD="$5"

export DEBIAN_FRONTEND=noninteractive

echo "=== [${NODE_NAME}] 1. Configuration /etc/hosts et mot de passe root ==="
sed -i '/127.0.1.1/d' /etc/hosts
for n in $(seq 1 "${NODE_COUNT}"); do
  ip="${SUBNET_PREFIX}.$((START_IP + n - 1))"
  # Évite les doublons si le provisioning est relancé (vagrant provision)
  grep -q "pve-0${n}.lab.local" /etc/hosts || echo "${ip} pve-0${n}.lab.local pve-0${n}" >> /etc/hosts
done
echo "root:${ROOT_PASSWORD}" | chpasswd

echo "=== [${NODE_NAME}] 2. Ajout du dépôt Proxmox VE 8 ==="
apt-get update -qq
apt-get install -y -qq wget gnupg2 curl
echo "deb [arch=amd64] http://proxmox.com bookworm pve-no-subscription" > /etc/apt/sources.list.d/pve-install-repo.list
wget -q https://proxmox.com -O /etc/apt/trusted.gpg.d/proxmox-release-bookworm.gpg

echo "=== [${NODE_NAME}] 3. Mise à jour et installation des paquets Proxmox ==="
apt-get update -qq
apt-get full-upgrade -y -qq
apt-get install -y -qq proxmox-ve postfix open-iscsi chrony

echo "=== [${NODE_NAME}] 4. Nettoyage du noyau Debian standard ==="
apt-get remove -y -qq linux-image-amd64 'linux-image-6.1*' || true
update-grub
rm -f /etc/apt/sources.list.d/pve-enterprise.list
