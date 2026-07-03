#!/bin/sh
# entrypoint.sh — c-runner

SHARED_DIR="/shared"

echo "[c-runner] Esperando clave pública del manager..."
TRIES=0
while [ ! -f "$SHARED_DIR/authorized_keys" ]; do
    sleep 1
    TRIES=$((TRIES + 1))
    if [ "$TRIES" -ge 30 ]; then
        echo "[c-runner] ERROR: No se recibió la clave pública del manager."
        exit 1
    fi
done

echo "[c-runner] Clave encontrada. Iniciando sshd..."
exec /usr/sbin/sshd -D -e