<h1 align="center">NeoSim</h1>

<p align="center">
  <a href="https://research.neoteai.com/assets/n0-foundation-paper.pdf"><img src="https://img.shields.io/static/v1?label=Paper&message=Technical%20Report&color=red"></a>
  <a href="http://research.neoteai.com/n0-foundation"><img src="https://img.shields.io/badge/Project-Website-blue"></a>
  <a href="https://huggingface.co/datasets/NeoteAIEmbodied/OpenNeoData"><img src="https://img.shields.io/static/v1?label=%F0%9F%A4%97%20Dataset&message=HuggingFace&color=yellow"></a>
  <a href="https://modelscope.cn/datasets/NeoteAI/OpenNeoData"><img src="https://img.shields.io/static/v1?label=%F0%9F%A4%96%20Dataset&message=ModelScope&color=purple"></a>
</p>

NeoSim simulates contact-rich manipulation with tactile sensors, for collecting scripted demonstrations and evaluating policies. It is the simulation suite of NeoBenchmark (N₀-Foundation), built on [UniVTAC](https://arxiv.org/abs/2602.10093), NVIDIA Isaac Lab and TacEx.

This copy is the `neosim/` directory of [neoteai/N0-Foundation](https://github.com/neoteai/N0-Foundation) at commit `dc47576`, with the [changes](#changes-from-upstream) needed to install and run it and to read contact forces in newtons.

## Installation

Needs Ubuntu 22.04, an NVIDIA RTX GPU, conda, a CUDA 12.x toolkit and about 35 GB of disk.

```bash
git clone https://github.com/gist-ailab/neo_sim.git && cd neo_sim
bash setup.sh                                  # options are listed at the top of the file
conda activate UniVTAC
bash collect_data.sh insert_hole demo 0 0 0 1  # one episode, to check the install
```

`setup.sh` also downloads TacEx and the assets, which are not stored in this repository. For a manual install, see the [Installation Guide](./docs/Installation.md).

## Usage

**Collect demonstrations** with a task from `envs/` and a config from `task_config/`:

```bash
python scripts/collect_data.py insert_USB demo            # camera and tactile images, with video
python scripts/collect_data.py insert_USB collect_force   # per-vertex contact forces
```

Episodes are saved as HDF5 files under the config's `save_dir`. See [Data Collection](./docs/Collection.md), [Tactile Representations](./docs/TactileRepresentations.md) and [Videos and GUI](./docs/Visualization.md).

**Evaluate a policy** that runs on its own server, through the clients in `eval/`:

```bash
UNIVTAC_HEADLESS=1 UNIVTAC_STEPS_PER_ACTION=2 python eval/eval_pi05_single_joint_cl.py lift_can collect_force \
    --server_port 8000 --prompt "<training prompt>" --force_field
```

With `--force_field`, the pi0.5 clients also send each gel's force field (48 × 64 × 3, newtons). See [eval/README.md](./eval/README.md) for the protocol and the other clients. Small policies such as ACT can run inside the simulator process instead; see [Deploy Your Policy](./docs/Deploy.md).

## Changes from upstream

- **Forces are in newtons**, `-grad / dt²`. The original returns `-grad`, so multiply data made with it by 14,400 (120 Hz).
- **`setup.sh` is complete.** It fetches TacEx ([N0-Foundation#3](https://github.com/neoteai/N0-Foundation/pull/3)), the [assets](https://huggingface.co/datasets/NeoteAIEmbodied/NeoSim-Assets) and the missing calibration files, all at pinned versions.
- **Camera images are correct on Blackwell GPUs** (RTX 50, RTX PRO), where DLSS Ray Reconstruction is switched off.
- **Data is saved when `video_frequency` is 0.** Upstream saved nothing.
- **The pi0.5 evaluation clients accept `--force_field`.**

## Known limits

- **Held objects slip** with the default friction settings (a 1.5 N can at about 4 cm/s), which are kept to stay comparable with published results. Small forces are noisy for the same reason.
- No trained policy has been evaluated with this copy yet, and only 6 of the 20 tasks have been run.

[Verification](./docs/Verification.md) has the measurements and the list of what was run.

## Tasks

![NeoSim benchmark tasks](./docs/figures/neosim_tasks.png)

The 12 NeoSim benchmark tasks:

| Benchmark task | Module | Description |
|---|---|---|
| **Pour Ball** | `pour_ball` | Grasp a cup and pour the ball inside it out onto a plate (force-regulated carry & tilt) |
| **Unplug & Plug Charger** | `phone_socket_replug` | Pull a charger plug out of its socket and re-insert it into another |
| **Plug USB** | `insert_USB` | Peg-in-hole insertion of a USB connector into a slot |
| **Grasp Chip** | `grasp_chip` | Grasp a fragile chip without crushing it (tactile force limit) |
| **Insert Screw** | `dual_screw_sleeve` | One arm holds the sleeve, the other inserts a screw into its bore |
| **Place Gears** | `dual_gear_holder` | Pick gears and thread each onto one of the holder's vertical pegs |
| **Unstack Bowl** | `dual_bowl_unstack` | Grasp the top bowl of a nested pair by its rim, lift it out, set it aside |
| **Cup Handover** | `dual_cup_handover_place` | One arm grasps a cup, hands it to the other arm, which places it |
| **Stack Cups** | `dual_cup_place_stack` | Bring two separated cups together into a centered nested stack |
| **Stack Plates** | `dual_plate_place_stack` | Bring two separated plates together into a centered stack |
| **Stack Bowls** | `dual_bowl_place_stack` | Bring two separated bowls together into a centered nested stack |
| **Unstack Cup** | `dual_cup_unstack` | Grasp the top cup of a nested pair, lift it out, set it aside |

Eight more come from UniVTAC: `lift_bottle`, `lift_can`, `insert_HDMI`, `insert_hole`, `insert_tube`, `pull_out_key`, `put_bottle_in_shelf` and `grasp_classify`. [Tasks](./docs/Tasks.md) gives each task's steps and success criteria. To add your own, see [Task Creation](./docs/TaskCreation.md) and the [Asset Pipeline](./docs/AssetPipeline.md).

## Attribution

This repository is a **derivative work of [UniVTAC](https://github.com/byml-c/UniVTAC)** by Chen et al. (arXiv:2602.10093; original datasets: [HuggingFace](https://huggingface.co/datasets/byml/UniVTAC) / [ModelScope](https://modelscope.cn/datasets/byml2024/UniVTAC)), used and modified under the MIT License. Major modifications in NeoSim include: a new visuo-tactile representation (`gel_particle`) and force-field tooling; twelve additional tasks (four single-arm — `insert_USB`, `grasp_chip`, `pour_ball`, `phone_socket_replug` — and eight dual-arm) together with their procedurally generated assets (`scripts/asset_tools/`); revised and audited evaluation success criteria; additional task/eval configurations; and policy-server evaluation clients for multiple baselines. See [NOTICE](./NOTICE) for details, and please cite the UniVTAC paper (below) when using the underlying benchmark.

## Citation

If you use NeoSim, please cite the N₀-Foundation technical report:

```bibtex
@misc{n0foundation,
      title={N0-Foundation: Towards the Age of Tactile Intelligence},
      author={NeoteAI Team and TEAI Team},
      year={2026},
      url={https://research.neoteai.com/assets/n0-foundation-paper.pdf},
      note={Technical Report}
}
```

NeoSim builds on the UniVTAC simulator — please also cite:

```
@article{chen2026univtac,
  title={UniVTAC: A Unified Simulation Platform for Visuo-Tactile Manipulation Data Generation, Learning, and Benchmarking},
  author={Chen, Baijun and Wan, Weijie and Chen, Tianxing and Guo, Xianda and Xu, Congsheng and Qi, Yuanyang and Zhang, Haojie and Wu, Longyan and Xu, Tianling and Li, Zixuan and others},
  journal={arXiv preprint arXiv:2602.10093},
  year={2026}
}
```

## License

[MIT](./LICENSE), as is the UniVTAC work it derives from. TacEx and the assets, which `setup.sh` downloads, keep their own terms; see [NOTICE](./NOTICE).
