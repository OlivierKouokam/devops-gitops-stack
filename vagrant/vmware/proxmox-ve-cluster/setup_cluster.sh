#!/usr/bin/env bash
set -euo pipefail

NODE_NAME="$1"
NODE_IP="$2"
MASTER_IP="$3"
ROOT_PASSWORD="$4"
IS_MASTER="$5"

# S'assurer que le démon Proxmox Cluster File System est prêt
systemctl is-active --quiet pve-cluster || systemctl start pve-cluster
sleep 5

if [ "${IS_MASTER}" = "true" ]; then
  if [ ! -f /etc/pve/corosync.conf ]; then
    echo "[Cluster] Création du cluster 'pve-cluster' sur ${NODE_NAME} (${NODE_IP})..."
    pvecm create pve-cluster --link0 "${NODE_IP}"
  else
    echo "[Cluster] Le cluster existe déjà sur ${NODE_NAME}."
  fi
else
  if [ ! -f /etc/pve/corosync.conf ]; then
    echo "[Cluster] Attente de la disponibilité du nœud maître (${MASTER_IP})..."
    until sshpass -p "${ROOT_PASSWORD}" ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 root@"${MASTER_IP}" "test -f /etc/pve/corosync.conf" 2>/dev/null; do
      sleep 5
    done

    echo "[Cluster] Configuration des clés SSH pour la jonction automatique..."
    [ -f /root/.ssh/id_rsa ] || ssh-keygen -t rsa -N "" -f /root/.ssh/id_rsa
    sshpass -p "${ROOT_PASSWORD}" ssh-copy-id -o StrictHostKeyChecking=no root@"${MASTER_IP}"

    echo "[Cluster] Jonction de ${NODE_NAME} au cluster via ${MASTER_IP}..."
    yes | pvecm add "${MASTER_IP}" --link0 "${NODE_IP}" --use_ssh 1
  else
    echo "[Cluster] ${NODE_NAME} est déjà membre du cluster."
  fi
fi
