# Arch Linux and Omarchy

This fork makes the 13 Ubuntu apps (`apps/*_ubuntu_py`) install and run natively on
64-bit ARM Arch Linux and its derivatives. The Ubuntu install path is kept. The Android,
Windows and QIM SDK apps are not ported.

## Requirements

- A Snapdragon machine whose NPU works under Linux (`/dev/fastrpc-cdsp` exists).
- The `fastrpc` package. It is in Omarchy's repository; elsewhere, build
  [qualcomm/fastrpc](https://github.com/qualcomm/fastrpc) first.
- The DSP firmware package for your machine, which provides `fastrpc_shell_unsigned_3`
  (for example `asus-zenbook-a16-firmware`). The launcher warns if it is missing.

## Run an app

The `qai-hub-apps` package on PyPI downloads Qualcomm's original apps, so install the
CLI from this checkout instead:

```bash
git clone -b arch-linux https://github.com/SpaceshipCreative/ai-hub-apps.git
cd ai-hub-apps
uv tool install --editable ./cli

qai-hub-apps fetch depth_estimation_ubuntu_py --model depth_anything_v3 -o ~
cd ~/depth_estimation_ubuntu_py
./launch.sh --test    # self-test
./launch.sh           # live, on http://localhost:8080
```

The first launch installs what is missing with pacman, after asking. It also downloads
the QAIRT SDK (2.6 GB) to `/opt/qcom/aistack/qairt`. To use a copy you already have, set
`QAIRT_ROOT` to the folder that contains `2.50.40.260831/`.

Add `SUDO=pkexec` to authorize installs in a graphical prompt instead of the terminal.

> [!WARNING]
> The web UI listens on every network interface and has no password. Use a firewall or a
> trusted network.

> [!CAUTION]
> Let an app finish or stop it with Ctrl+C once. Killing it while the NPU is busy can
> leave NPU memory allocated until the next reboot.

## What differs from Ubuntu

| Ubuntu | Arch |
| -- | -- |
| Runs in Docker by default | Always runs natively. The container would need the host's `libcdsprpc.so`, which depends on libraries the Ubuntu image lacks. |
| `apt` and PPAs | `pacman`, using the name table in [`arch_utils.sh`](apps/_shared/scripts/arch_utils.sh) |
| Python 3.11 from a PPA | Python 3.11 managed by `uv` |
| Qualcomm camera plugins | Not installed. Cameras are read through V4L2. |
| `--hexagon-version` required | Detected on Snapdragon X, X Plus and X2 laptops (tested on X2 only) |

Two changes help on every distribution: raw image-sensor nodes such as `qcom-camss` are
no longer picked as the default camera, and GStreamer starts with `Gst.init([])`, because
`Gst.init(None)` fails with the pinned PyGObject on current GStreamer releases.

Installing `fastrpc` also adds udev rules and services. From the next boot,
`cdsprpcd` and `adsprpcd` run as root, and `/dev/fastrpc-cdsp` belongs to the `fastrpc`
group. If an app then cannot open the NPU, run `sudo gpasswd -a "$USER" fastrpc` and log
in again.

## QAIRT version

Keep the pinned 2.50.40. On the X2 Elite with CDSP firmware `CDSP.HT.3.3-00304`, QAIRT
2.53.0 cannot open the NPU.

## Test results

Tested 2026-12-22 on an ASUS Zenbook A16 (Snapdragon X2 Elite, Omarchy, kernel 7.3.8),
installing everything from scratch into a clean Arch system. All 13 apps pass
`./launch.sh --test`. Depth estimation also ran live on the built-in camera at about
26 FPS.

Median time per inference, against TensorFlow Lite on the CPU with 8 threads:

| App | Model | CPU | NPU |
| -- | -- | --: | --: |
| ACT robot policy | act | 49 ms | 5.2 ms |
| Colourization | ddcolor | 93 ms | 35 ms |
| Depth estimation | depth_anything_v3 | 154 ms | 37 ms |
| EasyOCR | detector | 61 ms | 6.6 ms |
| EasyOCR | recognizer | 96 ms | CPU only |
| Face recognition | cavaface | 29 ms | 2.5 ms |
| LiDAR segmentation | salsanext | 152 ms | 15 ms |
| Hand gesture | palm detector | 8.9 ms | 0.33 ms |
| Hand gesture | hand landmarks | 2.6 ms | 0.18 ms |
| Hand gesture | gesture classifier | 0.9 ms | 0.10 ms |
| 3D object detection | yolo_2d_detection | 135 ms | 11 ms |
| 3D object detection | vgg_3d_detection | 40 ms | 2.7 ms |
| Portrait segmentation | sinet | 9.4 ms | 1.0 ms |
| PoseNet | posenet_mobilenet | 12 ms | 0.51 ms |
| Semantic segmentation | deeplab_xception | 68 ms | 4.0 ms |
| Video classification | resnet_2plus1d | 135 ms | 243 ms |
| YamNet | yamnet | 1.1 ms | 0.12 ms |

- The EasyOCR recognizer has dynamic shapes, which the NPU delegate does not support, so
  the app runs it on the CPU. This is the same on Ubuntu.
- Video classification is slower on the NPU than on 8 CPU threads.

Not tested: live microphone input (YamNet), the other models that some apps accept,
Snapdragon X laptops, and Docker on Ubuntu. In an Ubuntu 24.04 system on the same laptop,
depth estimation and YamNet installed and started, but Ubuntu's `qcom-fastrpc1` 1.0.15
could not open this laptop's NPU, also in a separate check that uses no app code.
