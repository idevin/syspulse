# SysPulse

Real-time **CPU · RAM · GPU · Swap** monitor for the **KDE Plasma 6** panel, with 12 design styles, live sparklines and a Bento-card detail popup.

![SysPulse styles](screenshots/01-styles-showcase.png)

## Features

- CPU, RAM, GPU and swap load in the panel (horizontal and vertical panels)
- GPU support for **NVIDIA, AMD and Intel** graphics, detected automatically from sysfs (no hardcoded PCI address)
- 12 design styles: Glass Pill, Cyber Neon, Liquid Bars, Minimal Mono, Retro Terminal, Dynamic Island, Neo-Brutalist, Aurora Gradient, Analog Dials, Live Sparklines, Clean Rings, Pure Icons
- Detail popup with Bento cards, history sparklines, memory in GiB, load average, GPU name / VRAM / temperature
- Constant widget width from 0 % to 100 % (no panel jitter)
- Configurable refresh interval (250–60 000 ms, default 1500 ms) and block order (default `cpu,ram,gpu,swap`)
- Interface languages: **English (default)**, Русский, Deutsch, 简体中文
- Reads CPU/memory from `/proc`; does not wake a suspended NVIDIA dGPU
- Real-time, load-driven animation of the CPU, RAM, GPU and swap icons (heartbeat and pin wave, memory-chip scan, GPU fan speed, swap transfer arrows)
- **Icon animation** toggle in the General settings (on by default)

## Screenshots

| Popup | Appearance settings | General settings |
|---|---|---|
| ![Popup](screenshots/02-popup-bento.png) | ![Appearance](screenshots/03-settings-appearance.png) | ![General](screenshots/04-settings-general.png) |

## GPU support

| Vendor | Source | Values |
|---|---|---|
| NVIDIA | `nvidia-smi`, only while the GPU is not runtime-suspended | utilisation, VRAM used/total, temperature, model name |
| AMD | `amdgpu` sysfs (`gpu_busy_percent`, `mem_info_vram_*`, hwmon) | utilisation, VRAM used/total, temperature, product name |
| Intel | `i915` sysfs GT frequencies (hwmon temperature if exposed) | frequency-based load estimate, temperature, PCI ID name |

On hybrid laptops an active NVIDIA dGPU is preferred. When the NVIDIA dGPU is asleep and an Intel or AMD integrated GPU is present, the integrated GPU is shown; if there is no other GPU, the widget reports the NVIDIA GPU as asleep. Systems without a supported GPU show "GPU unavailable" while CPU, RAM and swap keep working.

## Requirements

- KDE Plasma 6.0+
- Python 3
- Optional: `nvidia-smi` (NVIDIA driver) for NVIDIA utilisation, VRAM and temperature

## Installation

From the KDE Store: *Add Widgets…* → *Get New Widgets…* → *Download New Plasma Widgets* → search **SysPulse**.

From a [release file](https://github.com/idevin/syspulse/releases/latest):

```bash
kpackagetool6 --type Plasma/Applet --install org.id.syspulse-2.1.0.plasmoid
# or upgrade:
kpackagetool6 --type Plasma/Applet --upgrade org.id.syspulse-2.1.0.plasmoid
```

From a source checkout (repository root contains `metadata.json` and `contents/`):

```bash
git clone https://github.com/idevin/syspulse.git
kpackagetool6 --type Plasma/Applet --install syspulse
```

Log out and back in, or restart Plasma (`systemctl --user restart plasma-plasmashell`), if the widget does not appear immediately.

## Configuration

Right-click the widget → *Configure SysPulse…*

- **General:** interface language, update interval, block order, icon animation toggle, with a compact live preview directly below the controls
- **Appearance:** design style with a pinned live preview and a scrollable gallery

## Tests

```bash
python3 tests/test_gpu.py
```

## Building the package

```bash
zip -r org.id.syspulse-2.1.0.plasmoid metadata.json contents LICENSE
```

## Support & Donations

If SysPulse is useful to you, consider supporting its development. 💙
**All donations go toward paying for the developer server** that hosts builds, testing and development.

| | Method | Network | Address |
|:---:|:---|:---:|:---|
| 🪙 | **USDT** | `TRC-20` | `THE9R17iLeBTgq2d9FprJkPTjZuWGmt8p3` |

> 📋 Click the copy icon next to the address to copy it, and please send **USDT only via the TRC-20 network**.

Thank you for keeping the project running! 🙏

## License

[GPL-3.0-or-later](LICENSE) © Ilya Devin
