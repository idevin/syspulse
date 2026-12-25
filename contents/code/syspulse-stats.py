#!/usr/bin/env python3
# syspulse-stats: one-shot JSON telemetry for the SysPulse plasmoid.
# CPU: delta of aggregate /proc/stat since previous run (state in XDG_RUNTIME_DIR), no sleep.
# GPU: auto-detects NVIDIA, AMD and Intel GPUs from sysfs (no hardcoded PCI address).
#      A runtime-suspended NVIDIA dGPU is never woken up with nvidia-smi.
import glob, json, os, re, subprocess, time

STATE = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "syspulse_cpu.state")
# Overridable roots (used by the unit tests with mock sysfs trees)
PCI_ROOT = os.environ.get("SYSPULSE_PCI_ROOT", "/sys/bus/pci/devices")
DRM_ROOT = os.environ.get("SYSPULSE_DRM_ROOT", "/sys/class/drm")
NVIDIA_SMI = os.environ.get("SYSPULSE_NVIDIA_SMI", "nvidia-smi")

VENDOR_NVIDIA, VENDOR_AMD, VENDOR_INTEL = "0x10de", "0x1002", "0x8086"


def cpu_times():
    with open("/proc/stat") as f:
        parts = [int(x) for x in f.readline().split()[1:]]
    idle = parts[3] + (parts[4] if len(parts) > 4 else 0)
    total = sum(parts[:8])  # exclude guest fields (already included in user/nice)
    return idle, total


def cpu_pct():
    idle, total = cpu_times()
    prev = None
    try:
        with open(STATE) as f:
            prev = json.load(f)
    except Exception:
        prev = None
    pct = None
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


def meminfo():
    d = {}
    with open("/proc/meminfo") as f:
        for line in f:
            k, v = line.split(":", 1)
            d[k] = int(v.split()[0]) * 1024
    return d


# ---------------------------------------------------------------- GPU helpers
def read(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except Exception:
        return None


def num(x):
    try:
        return float(x)
    except Exception:
        return None


def clamp_pct(v):
    return max(0.0, min(100.0, v))


def is_display(dev):
    cls = read(os.path.join(dev, "class")) or ""
    return cls.lower().startswith("0x03")


def empty_gpu():
    return {"available": False, "suspended": False, "name": "", "util": 0,
            "mem_used": 0, "mem_total": 0, "temp": None}


def hwmon_temp(dev):
    for hw in sorted(glob.glob(os.path.join(dev, "hwmon", "hwmon*"))):
        # prefer the sensor labelled "edge" (AMD), otherwise temp1
        chosen = None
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


def pci_ids_name(dev, vendor_name):
    dev_id = (read(os.path.join(dev, "device")) or "").lower().replace("0x", "")
    return "%s GPU [%s]" % (vendor_name, dev_id) if dev_id else "%s GPU" % vendor_name


def drm_devices(vendor):
    out = []
    for card in sorted(glob.glob(os.path.join(DRM_ROOT, "card*"))):
        if not re.match(r"^card\d+$", os.path.basename(card)):
            continue  # skip connectors such as card0-HDMI-A-1
        dev = os.path.join(card, "device")
        if (read(os.path.join(dev, "vendor")) or "").lower() == vendor and is_display(dev):
            out.append((card, dev))
    return out


# ---------------------------------------------------------------- NVIDIA
def nvidia_devices():
    devs = []
    for d in sorted(glob.glob(os.path.join(PCI_ROOT, "*"))):
        if (read(os.path.join(d, "vendor")) or "").lower() == VENDOR_NVIDIA and is_display(d):
            devs.append(d)
    return devs


def nvidia_query(bus_id):
    try:
        r = subprocess.run([NVIDIA_SMI, "--query-gpu=pci.bus_id,utilization.gpu,memory.used,memory.total,temperature.gpu,name",
                            "--format=csv,noheader,nounits"], capture_output=True, text=True, timeout=1.5)
    except Exception:
        return None
    if r.returncode != 0 or not r.stdout.strip():
        return None
    rows = []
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


def nvidia_gpu():
    """Returns (gpu_dict or None, suspended_flag)."""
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
def amd_gpu():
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
def intel_freqs(card, dev):
    """Return (current, min, max) MHz from i915 sysfs, trying known layouts."""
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


def intel_gpu():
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


def gpu():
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


def main():
    m = meminfo()
    mt, ma = m.get("MemTotal", 0), m.get("MemAvailable", 0)
    st, sf = m.get("SwapTotal", 0), m.get("SwapFree", 0)
    la = os.getloadavg()
    res = {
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
