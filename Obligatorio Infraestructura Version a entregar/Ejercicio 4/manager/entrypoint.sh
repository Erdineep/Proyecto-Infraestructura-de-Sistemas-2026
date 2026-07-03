#!/bin/sh
set -e

KEY_DIR="/home/manager/.ssh"
SHARED_DIR="/shared"


SOCK="/var/run/docker.sock"
if [ -S "$SOCK" ]; then
    HOST_GID=$(stat -c '%g' "$SOCK")
    echo "[manager] Docker socket encontrado (GID en host: $HOST_GID)"
    if ! getent group "$HOST_GID" > /dev/null 2>&1; then
        addgroup -g "$HOST_GID" dockerhost
        echo "[manager] Grupo 'dockerhost' creado con GID $HOST_GID"
    else
        EXISTING=$(getent group "$HOST_GID" | cut -d: -f1)
        echo "[manager] Reusando grupo existente '$EXISTING' (GID $HOST_GID)"
    fi
    adduser manager "$(getent group "$HOST_GID" | cut -d: -f1)"
    echo "[manager] Usuario 'manager' agregado al grupo del socket"
else
    echo "[manager] ADVERTENCIA: $SOCK no encontrado. El panel no podrá consultar Docker."
fi

echo "[manager] Generando par de claves SSH..."
ssh-keygen -t ed25519 -f "$KEY_DIR/id_ed25519" -N "" -q
chmod 600 "$KEY_DIR/id_ed25519"
chmod 644 "$KEY_DIR/id_ed25519.pub"
chown manager:manager "$KEY_DIR/id_ed25519" "$KEY_DIR/id_ed25519.pub"

echo "[manager] Publicando clave pública en volumen compartido..."
cp "$KEY_DIR/id_ed25519.pub" "$SHARED_DIR/authorized_keys"
chmod 644 "$SHARED_DIR/authorized_keys"
echo "[manager] Clave publicada en $SHARED_DIR/authorized_keys"

echo "[manager] Esperando que los runners inicien sshd (5s)..."
sleep 5

echo "[manager] Escaneando host keys de los runners..."
for runner in bash-runner c-runner ada-runner; do
    echo "[manager]   → $runner"
    ssh-keyscan -t ed25519,ecdsa,rsa -H "$runner" >> "$KEY_DIR/known_hosts" 2>&1 || \
        echo "[manager]   ⚠ No se pudo escanear $runner (puede no estar listo aún)"
done
chmod 644 "$KEY_DIR/known_hosts"
chown manager:manager "$KEY_DIR/known_hosts"

echo "[manager] Setup completo."
echo "[manager] Para conectarte manualmente:"
echo "  ssh -i $KEY_DIR/id_ed25519 runner@bash-runner"
echo "  ssh -i $KEY_DIR/id_ed25519 runner@c-runner"
echo "  ssh -i $KEY_DIR/id_ed25519 runner@ada-runner"
echo "[manager] Iniciando panel web en puerto 8080..."

exec su-exec manager python3 /home/manager/panel.py