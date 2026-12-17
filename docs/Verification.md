# Verification of this copy

Run on an RTX PRO 6000 Blackwell with Ubuntu 22.04 and CUDA 12.8, 2026-12-16 and 17, with the GelSight Mini sensor.

## What was run

| Check | Result |
|---|---|
| Scripted expert, seed 0, one episode each: `insert_hole`, `insert_HDMI`, `insert_USB`, `grasp_chip`, `dual_cup_place_stack`, `lift_can` | all succeeded |
| `lift_can` with `collect_force` (dense gel) | succeeded, forces saved |
| `eval_pi05_single_joint_cl.py --force_field` on `lift_can`, replaying recorded joints | succeeded; fields matched the recorded ones (normal force correlation 0.997, error norm 7%) |
| `eval_pi05_dual_joint_cl.py --force_field` on `dual_cup_place_stack`, replaying recorded joints | all four fields arrived; the replay knocked a cup over and failed, cause not found |
| `setup.sh` on a fresh checkout | passed, in an environment that already had Isaac Sim, Isaac Lab and cuRobo |

Not run: a trained policy, the other evaluation clients, the other 14 tasks, the GF225 and XenseWS sensors.

## Force scale and friction

UIPC's contact energy carries a factor `dt²`, so the force is `-grad / dt²`. To check it, a 1.52 N can was gripped with 60-100 N per pad and held in the air.

With the default settings (`eps_velocity` 0.1 m/s, `newton.velocity_tol` 0.05 m/s) the can slid out at about 4 cm/s, because friction is weakened below `eps_velocity`. With `eps_velocity` 0.01 the slip fell to about 2 mm/s, and the vertical force on the pads approached the can's weight as the solver tolerance was tightened:

| `velocity_tol` (m/s) | Vertical force / weight |
|---|---|
| 0.001 | 86.3% |
| 0.0001 | 99.4% |
| 0.00002 | 99.97% |

## Other differences

- Images on Blackwell GPUs are not rendered exactly like the published data, because DLSS Ray Reconstruction is off.
- Repeated vertex ids are summed, and the sensor frame comes from `get_camera_pose_world` when TacEx has it. Neither changes the result with NeoSim's own TacEx.
