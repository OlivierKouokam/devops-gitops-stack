#!/usr/bin/env bash
set -euo pipefail

NODE_NAME="$1"
NODE_IP="$2"
GATEWAY_IP="$3"
ROOT_PASSWORD="$4"

export DEBIAN_FRONTEND=noninteractive

echo "[1/7] Configuration du mot de passe root..."
echo "root:${ROOT_PASSWORD}" | chpasswd

echo "[2/7] Configuration de /etc/hosts..."
sed -i '/127.0.1.1/d' /etc/hosts
grep -q "${NODE_IP}" /etc/hosts || echo "${NODE_IP} ${NODE_NAME}.lab.local ${NODE_NAME}" >> /etc/hosts

echo "[3/7] Ajout du dépôt officiel Proxmox VE 8 (Bookworm)..."
echo "deb [arch=amd64] http://proxmox.com bookworm pve-no-subscription" > /etc/apt/sources.list.d/pve-install-repo.list
wget -q https://proxmox.com -O /etc/apt/trusted.gpg.d/proxmox-release-bookworm.gpg

echo "[4/7] Mise à jour système et installation du noyau Proxmox..."
apt-get update && apt-get full-upgrade -y
apt-get install -y proxmox-default-kernel

echo "[5/7] Installation des paquets Proxmox VE..."
echo "postfix postfix/mailname string ${NODE_NAME}.lab.local" | debconf-set-selections
echo "postfix postfix/main_mailer_type string 'Local only'" | debconf-set-selections
apt-get install -y proxmox-ve postfix open-iscsi chrony sshpass

echo "[6/7] Configuration automatique du pont réseau vmbr0..."
# Détecter l'interface réseau qui porte l'IP publique (hors lo et eth0/enp0s3 NAT Vagrant)
BRIDGE_IFACE=$(ip -o -4 addr show | awk -v ip="${NODE_IP}" '$4 ~ ip {print $2}')

if [ -n "${BRIDGE_IFACE}" ]; then
  # Nettoyer l'ancienne configuration générée par Vagrant sur l'interface secondaire
  sed -i "/#VAGRANT-BEGIN/,/#VAGRANT-END/d" /etc/network/interfaces
  
  # Ajouter la configuration du bridge vmbr0 dans /etc/network/interfaces
  cat <<EOF >> /etc/network/interfaces

auto ${BRIDGE_IFACE}
iface ${BRIDGE_IFACE} inet manual

auto vmbr0
iface vmbr0 inet static
    address ${NODE_IP}/24
    gateway ${GATEWAY_IP}
    bridge-ports ${BRIDGE_IFACE}
    bridge-stp off
    bridge-fd 0
EOF
fi

echo "[7/7] Nettoyage du noyau Debian standard..."
apt-get remove -y linux-image-amd64 'linux-image-6.1*' os-prober || true
update-grub
