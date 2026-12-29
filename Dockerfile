FROM pytorch/pytorch:2.11.0-cuda12.8-cudnn9-runtime

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_BREAK_SYSTEM_PACKAGES=1 \
    GIT_PYTHON_REFRESH=quiet \
    HOME=/home/comfy \
    COMFY_DIR=/opt/ComfyUI \
    DATA_DIR=/mnt/comfydata/ComfyUI

# System libraries (git for ComfyUI-Manager, ffmpeg for VideoHelperSuite, GL/glib for opencv)
RUN apt-get update -qq && \
    apt-get install -y -qq --no-install-recommends \
      git curl ca-certificates ffmpeg libgl1 libglib2.0-0 libgomp1 && \
    rm -rf /var/lib/apt/lists/*

# Create writable app directory & non-root friendly permissions (Azure Container Apps may run as uid 10000)
RUN mkdir -p /opt /home/comfy /tmp && chmod -R 777 /home/comfy /tmp

# 1. Clone ComfyUI core
RUN git clone --depth 1 https://github.com/comfyanonymous/ComfyUI.git "${COMFY_DIR}"

# 2. Clone the exact 6 custom nodes used by MiniMax H3 All-in-One Workflow (v1 + v2)
RUN git clone --depth 1 https://github.com/ltdrdata/ComfyUI-Manager.git "${COMFY_DIR}/custom_nodes/ComfyUI-Manager" && \
    git clone --depth 1 https://github.com/kijai/ComfyUI-KJNodes.git "${COMFY_DIR}/custom_nodes/ComfyUI-KJNodes" && \
    git clone --depth 1 https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite.git "${COMFY_DIR}/custom_nodes/ComfyUI-VideoHelperSuite" && \
    git clone --depth 1 https://github.com/yusu-02/ComfyUI-Yusu-MiniMaxH3-Unified.git "${COMFY_DIR}/custom_nodes/ComfyUI-Yusu-MiniMaxH3-Unified" && \
    git clone --depth 1 https://github.com/T8mars/comfyui-minimax-h3-audio-T8.git "${COMFY_DIR}/custom_nodes/comfyui-minimax-h3-audio-T8" && \
    git clone --depth 1 https://github.com/evanspearman/ComfyMath.git "${COMFY_DIR}/custom_nodes/ComfyMath"

# 3. Pin preinstalled PyTorch/CUDA 12.8 stack so pip NEVER pulls duplicate CUDA 13 torch-2.16
RUN python3 - <<'PY' > /tmp/constraints.txt
import importlib.metadata as m
for pkg in ['torch', 'torchvision', 'torchaudio', 'triton', 'numpy']:
    try:
        print(f"{pkg}=={m.version(pkg)}")
    except Exception:
        pass
PY
RUN cat /tmp/constraints.txt

# 4. Install ComfyUI requirements (excluding torch/torchvision/torchaudio/torchsde so stack stays clean)
RUN grep -viE '^(torch|torchvision|torchaudio|torchsde)([<>=!~ ]|$)' "${COMFY_DIR}/requirements.txt" > /tmp/comfy_reqs.txt && \
    pip install --no-cache-dir -c /tmp/constraints.txt -r /tmp/comfy_reqs.txt && \
    pip install --no-cache-dir --no-deps torchsde trampoline

# 5. Install custom node dependencies (headless opencv to avoid GUI conflicts)
RUN pip install --no-cache-dir -c /tmp/constraints.txt \
      color-matcher matplotlib mss opencv-python-headless imageio-ffmpeg \
      GitPython PyGithub matrix-nio huggingface-hub typer rich toml chardet packaging "nh3>=0.3.7"

# 6. Ensure matching torchaudio for comfyui-minimax-h3-audio-T8 (if not already present)
RUN python3 -c "import torchaudio; print('torchaudio already installed:', torchaudio.__version__)" 2>/dev/null || \
    (TORCH_VER=$(python3 -c "import torch; print(torch.__version__.split('+')[0])") && \
     pip install --no-cache-dir --no-deps "torchaudio==${TORCH_VER}" --index-url https://download.pytorch.org/whl/cu128 || \
     pip install --no-cache-dir --no-deps torchaudio --index-url https://download.pytorch.org/whl/cu128)

# Verify clean import of torch + torchvision + torchaudio at build time
RUN python3 -c "import torch, torchvision, torchaudio; print('OK:', torch.__version__, torchvision.__version__, torchaudio.__version__)"

# Ensure ComfyUI tree is readable/writable regardless of container UID
RUN chmod -R a+rwX "${COMFY_DIR}"

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

WORKDIR ${COMFY_DIR}
EXPOSE 8188

ENTRYPOINT ["/entrypoint.sh"]
