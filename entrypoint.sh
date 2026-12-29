#!/bin/sh
set -eu

COMFY_DIR="${COMFY_DIR:-/opt/ComfyUI}"
DATA_DIR="${DATA_DIR:-/mnt/comfydata/ComfyUI}"
PORT="${PORT:-8188}"

echo "[$(date -u '+%Y-%m-%d %H:%M:%S UTC')] === ComfyUI MiniMax H3 (GHCR Pre-Built) ==="
nvidia-smi --query-gpu=name,memory.total,memory.free,driver_version --format=csv || true

# Link persistent folders from Azure Files (/mnt/comfydata/ComfyUI) when mounted
if [ -d "${DATA_DIR}" ]; then
  echo "Linking persistent directories from ${DATA_DIR}..."
  for d in models output input user; do
    mkdir -p "${DATA_DIR}/${d}"
    rm -rf "${COMFY_DIR}/${d}"
    ln -s "${DATA_DIR}/${d}" "${COMFY_DIR}/${d}"
  done
  echo "Models visible:"
  ls -1 "${COMFY_DIR}/models/diffusion_models" 2>/dev/null || true
else
  echo "WARNING: ${DATA_DIR} not mounted; using container-local folders."
fi

cd "${COMFY_DIR}"
exec python3 main.py \
  --listen 0.0.0.0 \
  --port "${PORT}" \
  --highvram \
  --preview-method auto \
  --disable-auto-launch
