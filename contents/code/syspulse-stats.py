#!/usr/bin/env python3
"""One-shot JSON telemetry helper for the SysPulse Plasma 6 widget.

The widget (contents/ui/main.qml) runs this script through the Plasma
"executable" data engine on every refresh tick. Each run prints exactly one
JSON object to stdout and exits:

    {
      "cpu": 12.3,             # CPU busy percentage since the previous run
      "cores": 16,             # logical CPU threads
      "load": [0.5, 0.4, 0.3], # load average for 1 / 5 / 15 minutes
      "ram_total": ..., "ram_used": ..., "ram": 41.0,    # bytes and percent
      "swap_total": ..., "swap_used": ..., "swap": 0.0,  # bytes and percent
      "gpu": {"available": true, "suspended": false, "name": "...",
              "util": 37.0, "mem_used": 1840.0, "mem_total": 8151.0,
              "temp": 54.0}
    }

How the metrics are collected
-----------------------------
* CPU: the aggregate "cpu" line of /proc/stat holds cumulative jiffy counters.
  The idle and total counters of the previous run are kept in a small state
  file in $XDG_RUNTIME_DIR; the busy percentage is the share of non-idle
  jiffies between the two runs. No sleeping is needed, except on the very
  first run, which takes a short 120 ms sample.
* RAM / swap: /proc/meminfo. Used RAM is MemTotal - MemAvailable (so
  reclaimable caches count as free); used swap is SwapTotal - SwapFree.
* Load average / cores: os.getloadavg() and os.cpu_count().
* GPU: detected automatically from sysfs, without hardcoded PCI addresses.
  NVIDIA cards are found on the PCI bus and queried with nvidia-smi, but only
  while they are not runtime-suspended, so a sleeping laptop dGPU is never
  woken. AMD cards are read from amdgpu sysfs (gpu_busy_percent,
  mem_info_vram_*, hwmon temperature). Intel load is estimated from the i915
  GT frequencies. On hybrid laptops an awake NVIDIA GPU wins; if it is asleep,
  an AMD or Intel GPU is reported instead.
* Network / disk: not collected; SysPulse shows CPU, RAM, GPU and swap only.

Environment overrides (used by tests/test_gpu.py with mock sysfs trees):
SYSPULSE_PCI_ROOT, SYSPULSE_DRM_ROOT, SYSPULSE_NVIDIA_SMI.
"""
# syspulse-stats: one-shot JSON telemetry for the SysPulse plasmoid.
# CPU: delta of aggregate /proc/stat since previous run (state in XDG_RUNTIME_DIR), no sleep.
# GPU: auto-detects NVIDIA, AMD and Intel GPUs from sysfs (no hardcoded PCI address).
#      A runtime-suspended NVIDIA dGPU is never woken up with nvidia-smi.
import glob, json, os, re, subprocess, time
from typing import Any, Dict, List, Optional, Tuple

#: Previous CPU counters ({"idle", "total", "t"}) written by the last run.
STATE: str = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "syspulse_cpu.state")
# Overridable roots (used by the unit tests with mock sysfs trees)
PCI_ROOT: str = os.environ.get("SYSPULSE_PCI_ROOT", "/sys/bus/pci/devices")
DRM_ROOT: str = os.environ.get("SYSPULSE_DRM_ROOT", "/sys/class/drm")
NVIDIA_SMI: str = os.environ.get("SYSPULSE_NVIDIA_SMI", "nvidia-smi")

#: PCI vendor IDs as printed by sysfs.
VENDOR_NVIDIA, VENDOR_AMD, VENDOR_INTEL = "0x10de", "0x1002", "0x8086"

#: Shape of the "gpu" object in the JSON output.
GpuInfo = Dict[str, Any]


def cpu_times() -> Tuple[int, int]:
    """Return (idle, total) jiffies from the aggregate "cpu" line of /proc/stat.

    Idle includes iowait. Only the first eight counters are summed, because the
    guest/guest_nice fields are already included in user/nice.
    """
    with open("/proc/stat") as f:
        parts = [int(x) for x in f.readline().split()[1:]]
    idle = parts[3] + (parts[4] if len(parts) > 4 else 0)
    total = sum(parts[:8])  # exclude guest fields (already included in user/nice)
    return idle, total


def cpu_pct() -> float:
    """Return the CPU busy percentage (0..100) since the previous run.

    Reads the counters saved by the previous run, computes the delta and stores
    the current counters for the next run (written atomically via a temp file).
    The saved sample is ignored if it is older than 60 s or its total did not
    grow; in that case, and on the very first run, a short 120 ms sample is
    taken instead.
    """
    idle, total = cpu_times()
    prev: Optional[Dict[str, Any]] = None
    try:
        with open(STATE) as f:
            prev = json.load(f)
    except Exception:
        prev = None
    pct: Optional[float] = None
    if prev and total > prev["total"] and (time.time() - prev.get("t", 0)) < 60:
        dt = total - prev["total"]
        di = idle - prev["idle"]
        pct = max(0.0, min(100.0, 100.0 * (dt - di) / dt))
    try:
        tmp = STATE + ".%d.tmp" % os.getpid()
        with open(tmp, "w") as f:
            json.dump({"idle": idle, "total": total, "t": time.time()}, f)
        os.replace(tmp, STATE)
    except Exception:
        pass
    if pct is None:
        # very first run: short 120 ms sample
        i0, t0 = idle, total
        time.sleep(0.12)
        i1, t1 = cpu_times()
        dt = max(1, t1 - t0)
        pct = max(0.0, min(100.0, 100.0 * (dt - (i1 - i0)) / dt))
    return pct


def meminfo() -> Dict[str, int]:
    """Parse /proc/meminfo into a dict mapping field name to value in bytes.

    The kernel reports these values in KiB; they are multiplied by 1024 here.
    """
    d: Dict[str, int] = {}
    with open("/proc/meminfo") as f:
        for line in f:
            k, v = line.split(":", 1)
            d[k] = int(v.split()[0]) * 1024
    return d


# ---------------------------------------------------------------- GPU helpers
def read(path: str) -> Optional[str]:
    """Return the stripped contents of a (sysfs) file, or None if it cannot be read."""
    try:
        with open(path) as f:
            return f.read().strip()
    except Exception:
        return None


def num(x: Any) -> Optional[float]:
    """Convert x to float, or return None if it is not a number."""
    try:
        return float(x)
    except Exception:
        return None


def clamp_pct(v: float) -> float:
    """Clamp a percentage value to the range 0..100."""
    return max(0.0, min(100.0, v))


def is_display(dev: str) -> bool:
    """Return True if the PCI device directory dev is a display controller (class 0x03xxxx)."""
    cls = read(os.path.join(dev, "class")) or ""
    return cls.lower().startswith("0x03")


def empty_gpu() -> GpuInfo:
    """Return the GPU result used when no supported GPU is found ("available" is False)."""
    return {"available": False, "suspended": False, "name": "", "util": 0,
            "mem_used": 0, "mem_total": 0, "temp": None}


def hwmon_temp(dev: str) -> Optional[float]:
    """Return the GPU temperature in degrees Celsius from the device hwmon sensors, or None.

    Prefers the sensor labelled "edge" (AMD), otherwise uses temp1_input.
    hwmon reports millidegrees Celsius.
    """
    for hw in sorted(glob.glob(os.path.join(dev, "hwmon", "hwmon*"))):
        # prefer the sensor labelled "edge" (AMD), otherwise temp1
        chosen: Optional[str] = None
        for label_file in sorted(glob.glob(os.path.join(hw, "temp*_label"))):
            if (read(label_file) or "").lower() == "edge":
                chosen = label_file[:-len("_label")] + "_input"
                break
        if not chosen:
            chosen = os.path.join(hw, "temp1_input")
        v = num(read(chosen))
        if v is not None:
            return round(v / 1000.0, 1)
    return None


def pci_ids_name(dev: str, vendor_name: str) -> str:
    """Build a fallback GPU name such as "Intel GPU [a7aa]" from the PCI device ID."""
    dev_id = (read(os.path.join(dev, "device")) or "").lower().replace("0x", "")
    return "%s GPU [%s]" % (vendor_name, dev_id) if dev_id else "%s GPU" % vendor_name


def drm_devices(vendor: str) -> List[Tuple[str, str]]:
    """List DRM cards of the given PCI vendor as (card_dir, device_dir) pairs.

    Only real cards (card0, card1, ...) are considered; connector entries such
    as card0-HDMI-A-1 and non-display devices are skipped.
    """
    out: List[Tuple[str, str]] = []
    for card in sorted(glob.glob(os.path.join(DRM_ROOT, "card*"))):
        if not re.match(r"^card\d+$", os.path.basename(card)):
            continue  # skip connectors such as card0-HDMI-A-1
        dev = os.path.join(card, "device")
        if (read(os.path.join(dev, "vendor")) or "").lower() == vendor and is_display(dev):
            out.append((card, dev))
    return out


# ---------------------------------------------------------------- NVIDIA
def nvidia_devices() -> List[str]:
    """Return the sysfs directories of NVIDIA display controllers on the PCI bus."""
    devs: List[str] = []
    for d in sorted(glob.glob(os.path.join(PCI_ROOT, "*"))):
        if (read(os.path.join(d, "vendor")) or "").lower() == VENDOR_NVIDIA and is_display(d):
            devs.append(d)
    return devs


def nvidia_query(bus_id: str) -> Optional[GpuInfo]:
    """Query nvidia-smi for utilisation, VRAM (MiB), temperature and name.

    bus_id is the PCI address of the GPU to pick when several NVIDIA GPUs are
    present; the first row is used if no row matches. Returns None if
    nvidia-smi is missing, fails, times out (1.5 s) or prints nothing.
    """
    try:
        r = subprocess.run([NVIDIA_SMI, "--query-gpu=pci.bus_id,utilization.gpu,memory.used,memory.total,temperature.gpu,name",
                            "--format=csv,noheader,nounits"], capture_output=True, text=True, timeout=1.5)
    except Exception:
        return None
    if r.returncode != 0 or not r.stdout.strip():
        return None
    rows: List[List[str]] = []
    for line in r.stdout.strip().splitlines():
        parts = [x.strip() for x in line.split(",")]
        if len(parts) >= 6:
            rows.append(parts)
    if not rows:
        return None
    chosen = rows[0]
    for row in rows:
        # nvidia-smi prints e.g. 00000000:01:00.0, sysfs uses 0000:01:00.0
        if row[0].lower().endswith(bus_id.lower()[4:]) or row[0].lower() == bus_id.lower():
            chosen = row
            break
    _, u, mu, mt, tp, name = chosen[:6]
    return {"util": num(u) or 0, "mem_used": num(mu) or 0, "mem_total": num(mt) or 0,
            "temp": num(tp) if tp not in ("[N/A]", "N/A", None) else None, "name": name}


def nvidia_gpu() -> Tuple[Optional[GpuInfo], bool]:
    """Detect an NVIDIA GPU.

    Returns (gpu_dict or None, suspended_flag). None means there is no NVIDIA
    display device. If every NVIDIA GPU is runtime-suspended, nvidia-smi is not
    called (it would wake the GPU) and a placeholder marked suspended is
    returned. If the GPU is awake but nvidia-smi fails, the hwmon temperature
    is used when available.
    """
    devs = nvidia_devices()
    if not devs:
        return None, False
    awake = [d for d in devs if (read(os.path.join(d, "power", "runtime_status")) or "") != "suspended"]
    if not awake:
        out = empty_gpu()
        out.update({"available": True, "suspended": True, "name": "NVIDIA (sleep)"})
        return out, True
    dev = awake[0]
    out = empty_gpu()
    out.update({"available": True, "name": "NVIDIA GPU"})
    q = nvidia_query(os.path.basename(dev))
    if q:
        out.update(q)
        if not out["name"]:
            out["name"] = "NVIDIA GPU"
    else:
        out["temp"] = hwmon_temp(dev)
    return out, False


# ---------------------------------------------------------------- AMD
def amd_gpu() -> Optional[GpuInfo]:
    """Detect an AMD GPU via amdgpu sysfs and return its metrics, or None.

    Utilisation comes from gpu_busy_percent, VRAM from mem_info_vram_used and
    mem_info_vram_total (converted to MiB), the temperature from hwmon and the
    name from product_name (falling back to the PCI device ID). If several AMD
    GPUs exist, a discrete one (dedicated VRAM reported and not boot_vga) is
    preferred.
    """
    devs = drm_devices(VENDOR_AMD)
    if not devs:
        return None
    card, dev = devs[0]
    # prefer a discrete AMD GPU (one with dedicated VRAM reported) if several exist
    for c, d in devs:
        if read(os.path.join(d, "mem_info_vram_total")) and (read(os.path.join(d, "boot_vga")) or "") == "0":
            card, dev = c, d
            break
    out = empty_gpu()
    name = read(os.path.join(dev, "product_name")) or pci_ids_name(dev, "AMD")
    busy = num(read(os.path.join(dev, "gpu_busy_percent")))
    used = num(read(os.path.join(dev, "mem_info_vram_used")))
    total = num(read(os.path.join(dev, "mem_info_vram_total")))
    out.update({"available": True, "name": name,
                "util": clamp_pct(busy) if busy is not None else 0,
                "mem_used": round(used / 1048576.0, 1) if used is not None else 0,
                "mem_total": round(total / 1048576.0, 1) if total is not None else 0,
                "temp": hwmon_temp(dev)})
    return out


# ---------------------------------------------------------------- Intel
def intel_freqs(card: str, dev: str) -> Tuple[Optional[float], Optional[float], Optional[float]]:
    """Return (current, min, max) GT frequency in MHz from i915 sysfs.

    Tries the known sysfs layouts (gt_*, rps_*, gt/gt0 subdirectories,
    *_act_/RPn/RP0 variants) under both the card and its device directory.
    Returns (None, None, None) if no usable frequency files exist.
    """
    bases = [dev, card,
             os.path.join(dev, "gt", "gt0"), os.path.join(card, "gt", "gt0"),
             os.path.join(dev, "gt_0"), os.path.join(card, "gt_0")]
    layouts = [("gt_cur_freq_mhz", "gt_min_freq_mhz", "gt_max_freq_mhz"),
               ("rps_cur_freq_mhz", "rps_min_freq_mhz", "rps_max_freq_mhz"),
               ("gt_act_freq_mhz", "gt_RPn_freq_mhz", "gt_RP0_freq_mhz"),
               ("rps_act_freq_mhz", "rps_RPn_freq_mhz", "rps_RP0_freq_mhz")]
    for base in bases:
        for cur_n, min_n, max_n in layouts:
            cur = num(read(os.path.join(base, cur_n)))
            mx = num(read(os.path.join(base, max_n)))
            mn = num(read(os.path.join(base, min_n)))
            if cur is None:
                cur = num(read(os.path.join(base, cur_n.replace("cur", "act"))))
            if cur is not None and mx:
                return cur, mn, mx
    return None, None, None


def intel_gpu() -> Optional[GpuInfo]:
    """Detect an Intel GPU and return its metrics, or None.

    i915 does not expose a busy percentage without extra permissions, so the
    load is estimated from the current GT frequency: its position between the
    minimum (RPn) and maximum (RP0) frequency, scaled to 0..100. VRAM is not
    reported for Intel GPUs.
    """
    devs = drm_devices(VENDOR_INTEL)
    if not devs:
        return None
    card, dev = devs[0]
    out = empty_gpu()
    cur, mn, mx = intel_freqs(card, dev)
    util = 0
    if cur is not None and mx:
        # Frequency-based load estimate: position of the current GT frequency
        # between the minimum (RPn) and maximum (RP0) frequency.
        lo = mn if (mn is not None and mx > mn) else 0.0
        util = clamp_pct(100.0 * (cur - lo) / (mx - lo)) if mx > lo else 0
    out.update({"available": True, "name": pci_ids_name(dev, "Intel"),
                "util": round(util, 1), "temp": hwmon_temp(dev)})
    return out


def gpu() -> GpuInfo:
    """Return the GPU to display, choosing between vendors.

    Priority: an awake NVIDIA GPU; otherwise an AMD GPU, then an Intel GPU; if
    the NVIDIA GPU is asleep and there is no other GPU, the suspended NVIDIA
    placeholder; otherwise empty_gpu(). Errors in any vendor probe are ignored
    so that CPU, RAM and swap are still reported.
    """
    try:
        nv, nv_suspended = nvidia_gpu()
    except Exception:
        nv, nv_suspended = None, False
    if nv and not nv_suspended:
        return nv
    # NVIDIA missing or asleep: use the integrated / other GPU if there is one
    for fn in (amd_gpu, intel_gpu):
        try:
            g = fn()
        except Exception:
            g = None
        if g:
            return g
    if nv:  # suspended NVIDIA and no other GPU
        return nv
    return empty_gpu()


def main() -> None:
    """Collect all metrics and print them as one JSON object to stdout."""
    m = meminfo()
    mt, ma = m.get("MemTotal", 0), m.get("MemAvailable", 0)
    st, sf = m.get("SwapTotal", 0), m.get("SwapFree", 0)
    la = os.getloadavg()
    res: Dict[str, Any] = {
        "cpu": round(cpu_pct(), 1),
        "cores": os.cpu_count(),
        "load": [round(x, 2) for x in la],
        "ram_total": mt, "ram_used": mt - ma,
        "ram": round(100.0 * (mt - ma) / mt, 1) if mt else 0,
        "swap_total": st, "swap_used": st - sf,
        "swap": round(100.0 * (st - sf) / st, 1) if st else 0,
        "gpu": gpu(),
    }
    print(json.dumps(res))


if __name__ == "__main__":
    main()
