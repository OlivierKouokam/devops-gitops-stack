#!/usr/bin/env bash
set -euo pipefail

NODE_INDEX="$1"
MASTER_IP="$2"
CLUSTER_NAME="$3"
ROOT_PASSWORD="$4"

# Attendre que le service Proxmox (pve-cluster) soit complètement prêt après le reboot
echo "=== [pve-0${NODE_INDEX}] Attente du démarrage des services Proxmox ==="
until systemctl is-active --quiet pve-cluster && systemctl is-active --quiet pvedaemon; do
  sleep 3
done

if [ "${NODE_INDEX}" -eq 1 ]; then
  # Nœud 1 : Création du cluster (idempotent)
  if [ ! -f /etc/pve/corosync.conf ]; then
    echo "=== [pve-01] Création du cluster '${CLUSTER_NAME}' ==="
    pvecm create "${CLUSTER_NAME}"
  else
    echo "=== [pve-01] Le cluster existe déjà ==="
  fi
else
  # Nœuds 2 et 3 : Jonction au cluster via pve-01 (idempotent)
  if [ ! -f /etc/pve/corosync.conf ]; then
    echo "=== [pve-0${NODE_INDEX}] Installation de sshpass et jonction au cluster (${MASTER_IP}) ==="
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq && apt-get install -y -qq sshpass

    # Récupération préalable de la clé SSH de pve-01 pour éviter le prompt interactif
    mkdir -p /root/.ssh
    ssh-keyscan -H "${MASTER_IP}" >> /root/.ssh/known_hosts 2>/dev/null

    # Attente que le port API/SSH du maître réponde, puis jonction
    until sshpass -p "${ROOT_PASSWORD}" ssh -o StrictHostKeyChecking=no root@"${MASTER_IP}" "test -f /etc/pve/corosync.conf"; do
      echo "En attente de l'initialisation de pve-01..."
      sleep 5
    done

    sshpass -p "${ROOT_PASSWORD}" pvecm add "${MASTER_IP}" --use_ssh 1
    echo "=== [pve-0${NODE_INDEX}] Nœud ajouté au cluster avec succès ! ==="
  else
    echo "=== [pve-0${NODE_INDEX}] Ce nœud fait déjà partie du cluster ==="
  fi
fi
