#!/usr/bin/env bash
# Install NeoSim on Ubuntu 22.04 with an NVIDIA GPU. Run from anywhere: bash setup.sh
# Safe to run again: finished downloads and builds are reused. Stops at the first error.
#
#   ENV_NAME=UniVTAC        conda environment; a value with "/" is used as a path
#   WORK=$HOME/CodeSpace    where Isaac Lab, cuRobo and vcpkg are cloned
#   CUDA_HOME=...           CUDA 12.x toolkit with nvcc (default: /usr/local/cuda-12.8, else /usr/local/cuda)
#   INSTALL_APT=1           also install the apt packages (uses sudo)
#
# Needs about 35 GB. Isaac Sim asks you to accept the NVIDIA licence; set OMNI_KIT_ACCEPT_EULA=YES once you have.
set -euo pipefail
REPO=$(cd "$(dirname "$0")" && pwd)
ENV_NAME=${ENV_NAME:-UniVTAC}; WORK=${WORK:-$HOME/CodeSpace}
ISAACLAB_REF=90b79bb2d44feb8d833f260f2bf37da3487180ba   # v2.1.1
CUROBO_REF=d64c4b005459db10c5dd867d8b30a87d5bda9bdb
VCPKG_REF=0e76439d21ed46792307e94b5b1b4c9890f5dae0
TACEX_REF=67a89dc126dc6708c2a23c2323590c663bef2e6f       # neoteai/N0-Foundation pull request 3
ASSETS_REF=af7f5f1f73bcdd82c4e8dd1376dbdf9f09de5bb6      # huggingface.co/datasets/NeoteAIEmbodied/NeoSim-Assets
UNIVTAC_REF=0dafa10262e22f486f160a55d6f11aeab12d8e7b     # univtac/UniVTAC main
say() { echo -e "\n[setup] $*"; }
clone() { [ -d "$3/.git" ] || git clone -q "$1" "$3"; git -C "$3" checkout -q "$2"; }
mkdir -p "$WORK"; WORK=$(cd "$WORK" && pwd)

if [ "${INSTALL_APT:-0}" = 1 ]; then
  say "apt packages"; sudo apt-get update -qq && sudo apt-get install -y ffmpeg build-essential git curl zip unzip tar pkg-config
fi
if [ -z "${CUDA_HOME:-}" ]; then [ -x /usr/local/cuda-12.8/bin/nvcc ] && CUDA_HOME=/usr/local/cuda-12.8 || CUDA_HOME=/usr/local/cuda; fi
[ -x "$CUDA_HOME/bin/nvcc" ] || { echo "No nvcc in $CUDA_HOME. Install a CUDA 12.x toolkit or set CUDA_HOME."; exit 1; }

say "[1/7] conda environment $ENV_NAME, torch 2.7.0"
source "$(conda info --base)/etc/profile.d/conda.sh"
case "$ENV_NAME" in */*) SEL=-p; [ -x "$ENV_NAME/bin/python" ] && HAVE=1 || HAVE=0;; *) SEL=-n; conda env list | grep -q "^$ENV_NAME " && HAVE=1 || HAVE=0;; esac
[ "$HAVE" = 1 ] || conda create -y -q $SEL "$ENV_NAME" python=3.10
set +u; conda activate "$ENV_NAME"; set -u
export PYTHONNOUSERSITE=1 CUDA_HOME CUDACXX="$CUDA_HOME/bin/nvcc" PATH="$CUDA_HOME/bin:$PATH"
pip install -q torch==2.7.0+cu128 torchvision==0.22.0+cu128 --index-url https://download.pytorch.org/whl/cu128

say "[2/7] Isaac Sim 4.5.0"
pip install -q 'isaacsim[all,extscache]==4.5.0.0' --extra-index-url https://pypi.nvidia.com

say "[3/7] Isaac Lab 2.1.1"
clone https://github.com/isaac-sim/IsaacLab $ISAACLAB_REF "$WORK/IsaacLab"
pip install -q 'setuptools<81' wheel toml flit_core
pip install -q flatdict==4.0.1 --no-build-isolation
for p in isaaclab isaaclab_assets isaaclab_mimic isaaclab_rl isaaclab_tasks; do
  pip install -q --no-build-isolation -e "$WORK/IsaacLab/source/$p"
done

say "[4/7] cuRobo"
clone https://github.com/NVlabs/curobo $CUROBO_REF "$WORK/curobo"
pip install -q setuptools_scm ninja
pip install -q --no-build-isolation -e "$WORK/curobo"

say "[5/7] TacEx source and binary assets"
T="$REPO/third_party/TacEx/source"; DATA="$T/tacex_assets/tacex_assets/data"
if [ ! -d "$T" ]; then
  tmp=$(mktemp -d); mkdir -p "$REPO/third_party"
  curl -sSfL "https://codeload.github.com/neoteai/N0-Foundation/tar.gz/$TACEX_REF" \
    | tar xz -C "$tmp" --strip-components=3 "N0-Foundation-$TACEX_REF/neosim/third_party"
  mv "$tmp/TacEx" "$REPO/third_party/TacEx"; rmdir "$tmp"
fi
if [ ! -f "$REPO/assets/objects/USB.usd" ] || [ ! -f "$DATA/Props/ball_wood.usd" ]; then
  pip install -q huggingface_hub
  tmp=$(mktemp -d)
  python -c "import sys; from huggingface_hub import snapshot_download as d; d('NeoteAIEmbodied/NeoSim-Assets', repo_type='dataset', revision=sys.argv[1], local_dir=sys.argv[2])" $ASSETS_REF "$tmp"
  mkdir -p "$REPO/assets" "$DATA"; cp -r "$tmp/assets/." "$REPO/assets/"; cp -r "$tmp/tacex_data/." "$DATA/"; rm -rf "$tmp"
fi
# The assets above were uploaded without their .npy files; UniVTAC, which NeoSim is based on, has them.
for f in GelSight_Mini/calibs/640x480/gelmap XenseWS/calibs/640x480/gelmap GF225/calibs/640x480/gelmap GF225/calibs/480x480/vitai_bg \
         GF225/optical_sim_utils/{ini_depth_extent,ini_depth_extent4,ini_depth_sim_d0,ini_depth_sim_d0_HE,ini_depth_sim_d1,ini_depth_sim_d1_HE,init_depth_0.003,init_depth_0.01244}; do
  [ -f "$DATA/Sensors/$f.npy" ] || curl -sSfL --create-dirs -o "$DATA/Sensors/$f.npy" \
    "https://raw.githubusercontent.com/univtac/UniVTAC/$UNIVTAC_REF/third_party/TacEx/source/tacex_assets/tacex_assets/data/Sensors/$f.npy"
done

say "[6/7] TacEx and libuipc (compiles for several minutes)"
clone https://github.com/microsoft/vcpkg $VCPKG_REF "$WORK/vcpkg"
[ -x "$WORK/vcpkg/vcpkg" ] || "$WORK/vcpkg/bootstrap-vcpkg.sh" -disableMetrics
pip install -q cmake==3.26.4 pybind11
pip install -q --no-build-isolation -e "$T/tacex_assets" -e "$T/tacex" -e "$T/tacex_tasks"
if ! python -c "import uipc, tacex_uipc, sys; sys.exit(not tacex_uipc.__file__.startswith(sys.argv[1]))" "$T" 2>/dev/null; then
  sed -i "s/build_args += \[\"-j4\"\]/build_args += [\"-j$(( ($(nproc) + 1) / 2 ))\"]/" "$T/tacex_uipc/setup.py"
  CMAKE_TOOLCHAIN_FILE="$WORK/vcpkg/scripts/buildsystems/vcpkg.cmake" VCPKG_OVERLAY_PORTS="$REPO/scripts/vcpkg-ports" \
  CMAKE_CUDA_ARCHITECTURES="${CMAKE_CUDA_ARCHITECTURES:-native}" pip install -v --no-build-isolation -e "$T/tacex_uipc" > "$WORK/libuipc-build.log" 2>&1 \
    || { grep -nE "error" "$WORK/libuipc-build.log" | head || true; echo "libuipc build failed; see $WORK/libuipc-build.log. Remove $T/tacex_uipc/build before trying again."; exit 1; }
fi

say "[7/7] remaining packages and check"
pip install -q numpy==1.26.4 warp-lang==1.12.1 transformers==5.5.4 trimesh==4.11.5 opencv-python==4.11.0.86 scipy==1.15.3 transforms3d==0.4.2 wildmeshing==0.4.1 msgpack==1.1.2 websockets==16.0
pip install -q "https://data.pyg.org/whl/torch-2.8.0%2Bcu128/torch_scatter-2.1.2%2Bpt28cu128-cp310-cp310-linux_x86_64.whl"
python - <<'PY'
import torch, torch_scatter, curobo, transforms3d, uipc, importlib.metadata as m
assert torch.cuda.is_available(), "torch sees no GPU"; torch.ones(2).cuda().sum()
print("OK:", ", ".join(f"{p} {m.version(p)}" for p in ("torch", "isaacsim", "isaaclab", "nvidia_curobo", "pyuipc", "tacex_uipc")))
PY
# Asset for configs with dense_gelpad: true; it needs Isaac Sim's own USD library on the path.
if [ ! -f "$DATA/Robots/Franka/GelSight_Mini/Gripper/uipc_gelpads_dense_wrist.usd" ]; then
  EXT=$(python -c "import glob, sysconfig; print(glob.glob(sysconfig.get_paths()['purelib'] + '/isaacsim/extscache/omni.usd.libs-*')[0])")
  PYTHONPATH="$EXT" LD_LIBRARY_PATH="$EXT/bin:$EXT/pxr/.libs" python "$REPO/scripts/asset_tools/make_dense_gelpad.py"
fi
echo "Try one episode:  conda activate $ENV_NAME && cd $REPO && bash collect_data.sh insert_hole demo 0 0 0 1"
