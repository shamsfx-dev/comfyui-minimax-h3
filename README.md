# ComfyUI + MiniMax H3 (GHCR Pre-Built Image)

Pre-built Docker image for Azure Container Apps (`Consumption-GPU-NC24-A100`) with:
- `pytorch/pytorch:2.11.0-cuda12.8-cudnn9-runtime` + matching `torchaudio`
- `ComfyUI` core + 5 custom nodes (`Manager`, `KJNodes`, `VideoHelperSuite`, `Yusu-MiniMaxH3-Unified`, `comfyui-minimax-h3-audio-T8`)
- `GIT_PYTHON_REFRESH=quiet`, non-root UID safe permissions
- Auto-symlinks `/mnt/comfydata/ComfyUI/{models,output,input,user}` on startup
- Zero `pip install` wait on cold starts (42 GiB models stay on Azure Files, NOT baked into the image)
