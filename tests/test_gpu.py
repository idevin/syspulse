#!/usr/bin/env python3
"""Unit tests for GPU detection in contents/code/syspulse-stats.py.

Each test builds a temporary mock sysfs tree (fake PCI devices and DRM cards)
and a fake nvidia-smi executable, points the script at them through the
SYSPULSE_PCI_ROOT, SYSPULSE_DRM_ROOT and SYSPULSE_NVIDIA_SMI environment
variables, runs the script and checks the "gpu" object of its JSON output.
The fake nvidia-smi records that it was called, which lets the tests prove
that a runtime-suspended NVIDIA GPU is never woken up.

Run with:  python3 tests/test_gpu.py
"""
# Unit tests for syspulse-stats.py GPU detection using mock sysfs trees.
import json, os, stat, subprocess, sys, tempfile, unittest

# Path of the telemetry script under test.
SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "contents", "code", "syspulse-stats.py")
# Keys that every "gpu" object in the JSON output must contain.
KEYS = {"available", "suspended", "name", "util", "mem_used", "mem_total", "temp"}


def w(path: str, text: object) -> None:
    """Create a file (and its parent directories) containing text followed by a newline."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(str(text) + "\n")


class GpuTests(unittest.TestCase):
    """GPU detection scenarios using mock sysfs trees and a fake nvidia-smi."""

    def setUp(self) -> None:
        """Create a fresh temporary directory with empty pci/ and drm/ roots for each test."""
        self.tmp = tempfile.TemporaryDirectory()
        self.pci = os.path.join(self.tmp.name, "pci")
        self.drm = os.path.join(self.tmp.name, "drm")
        os.makedirs(self.pci); os.makedirs(self.drm)
        self.smi = os.path.join(self.tmp.name, "nvidia-smi")
        self.smi_log = os.path.join(self.tmp.name, "smi_called")

    def tearDown(self) -> None:
        """Remove the temporary directory created by setUp."""
        self.tmp.cleanup()

    def fake_smi(self, body: str) -> None:
        """Write an executable fake nvidia-smi that touches a marker file when run and then executes body."""
        with open(self.smi, "w") as f:
            f.write("#!/bin/sh\ntouch '%s'\n%s\n" % (self.smi_log, body))
        os.chmod(self.smi, os.stat(self.smi).st_mode | stat.S_IEXEC)

    def pci_dev(self, addr: str, vendor: str, cls: str, runtime: str | None = None) -> str:
        """Create a fake PCI device with vendor and class files, optionally with a power runtime_status."""
        d = os.path.join(self.pci, addr)
        w(os.path.join(d, "vendor"), vendor); w(os.path.join(d, "class"), cls)
        if runtime:
            w(os.path.join(d, "power", "runtime_status"), runtime)
        return d

    def drm_card(self, card: str, vendor: str, cls: str = "0x030000", **files: str) -> str:
        """Create a fake DRM card whose device has the given vendor/class and extra sysfs files.

        A double underscore in a keyword name stands for a subdirectory separator,
        e.g. gt__gt0__rps_cur_freq_mhz. A connector directory (cardN-HDMI-A-1) is
        created as well, to check that connectors are ignored.
        """
        dev = os.path.join(self.drm, card, "device")
        w(os.path.join(dev, "vendor"), vendor); w(os.path.join(dev, "class"), cls)
        for k, v in files.items():
            w(os.path.join(dev, k.replace("__", "/")), v)
        os.makedirs(os.path.join(self.drm, card + "-HDMI-A-1"), exist_ok=True)
        return dev

    def run_script(self) -> dict:
        """Run syspulse-stats.py against the mock trees and return its "gpu" object.

        Also checks that the script exits successfully, prints nothing to stderr
        and that the JSON output contains all top-level telemetry keys.
        """
        env = dict(os.environ, SYSPULSE_PCI_ROOT=self.pci, SYSPULSE_DRM_ROOT=self.drm,
                   SYSPULSE_NVIDIA_SMI=self.smi, XDG_RUNTIME_DIR=self.tmp.name)
        r = subprocess.run([sys.executable, SCRIPT], capture_output=True, text=True, env=env, timeout=20)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(r.stderr, "")
        d = json.loads(r.stdout)
        for k in ("cpu", "cores", "load", "ram_total", "ram_used", "ram", "swap_total", "swap_used", "swap", "gpu"):
            self.assertIn(k, d)
        self.assertEqual(set(d["gpu"].keys()), KEYS)
        return d["gpu"]

    def test_nvidia_active(self) -> None:
        """An active NVIDIA dGPU next to an Intel iGPU is reported with nvidia-smi utilisation, VRAM, temperature and name; the audio function is ignored."""
        self.pci_dev("0000:00:02.0", "0x8086", "0x030000")
        self.pci_dev("0000:01:00.0", "0x10de", "0x030000", "active")
        self.pci_dev("0000:01:00.1", "0x10de", "0x040300", "active")  # audio function, ignored
        self.fake_smi("echo '00000000:01:00.0, 37, 1840, 8151, 54, NVIDIA GeForce RTX 5060 Laptop GPU'")
        g = self.run_script()
        self.assertTrue(os.path.exists(self.smi_log))
        self.assertEqual((g["available"], g["suspended"], g["util"], g["mem_used"], g["mem_total"], g["temp"]),
                         (True, False, 37.0, 1840.0, 8151.0, 54.0))
        self.assertIn("RTX 5060", g["name"])

    def test_nvidia_other_pci_address(self) -> None:
        """An NVIDIA GPU at a non-default PCI address is detected, and a [N/A] temperature becomes None."""
        self.pci_dev("0000:02:00.0", "0x10de", "0x030200", "active")
        self.fake_smi("echo '00000000:02:00.0, 12, 100, 4096, [N/A], NVIDIA T1000'")
        g = self.run_script()
        self.assertEqual((g["util"], g["temp"], g["name"]), (12.0, None, "NVIDIA T1000"))

    def test_nvidia_suspended_only(self) -> None:
        """A runtime-suspended NVIDIA GPU with no other GPU is reported as suspended, and nvidia-smi is not called."""
        self.pci_dev("0000:01:00.0", "0x10de", "0x030000", "suspended")
        self.fake_smi("echo 'should not run'")
        g = self.run_script()
        self.assertFalse(os.path.exists(self.smi_log), "nvidia-smi must not wake a suspended dGPU")
        self.assertEqual((g["available"], g["suspended"], g["util"]), (True, True, 0))

    def test_nvidia_suspended_with_intel_igpu(self) -> None:
        """When the NVIDIA dGPU is suspended and an Intel iGPU exists, the Intel GPU is shown and nvidia-smi is not called."""
        self.pci_dev("0000:01:00.0", "0x10de", "0x030000", "suspended")
        self.drm_card("card0", "0x8086", gt_cur_freq_mhz="800", gt_min_freq_mhz="100", gt_max_freq_mhz="1500", device="0xa7aa")
        self.fake_smi("echo 'should not run'")
        g = self.run_script()
        self.assertFalse(os.path.exists(self.smi_log))
        self.assertEqual((g["available"], g["suspended"]), (True, False))
        self.assertEqual(g["util"], 50.0)
        self.assertEqual(g["name"], "Intel GPU [a7aa]")

    def test_amd(self) -> None:
        """An AMD GPU reports gpu_busy_percent, VRAM in MiB, the hwmon "edge" temperature and product_name."""
        dev = self.drm_card("card1", "0x1002", gpu_busy_percent="63", mem_info_vram_used=str(2 * 1024**3),
                            mem_info_vram_total=str(8 * 1024**3), product_name="AMD Radeon RX 7800 XT", boot_vga="1")
        w(os.path.join(dev, "hwmon", "hwmon3", "temp1_label"), "edge")
        w(os.path.join(dev, "hwmon", "hwmon3", "temp1_input"), "61000")
        g = self.run_script()
        self.assertEqual((g["available"], g["util"], g["mem_used"], g["mem_total"], g["temp"], g["name"]),
                         (True, 63.0, 2048.0, 8192.0, 61.0, "AMD Radeon RX 7800 XT"))

    def test_amd_without_product_name(self) -> None:
        """An AMD GPU without product_name gets a fallback name built from its PCI device ID, and no temperature if hwmon is absent."""
        self.drm_card("card0", "0x1002", gpu_busy_percent="5", device="0x164e")
        g = self.run_script()
        self.assertEqual((g["util"], g["name"], g["temp"]), (5.0, "AMD GPU [164e]", None))

    def test_intel_new_layout(self) -> None:
        """An Intel GPU with the gt/gt0 rps_* frequency layout estimates 100 % load when running at its maximum frequency."""
        dev = self.drm_card("card0", "0x8086", device="0x9a49")
        w(os.path.join(dev, "gt", "gt0", "rps_cur_freq_mhz"), "1300")
        w(os.path.join(dev, "gt", "gt0", "rps_min_freq_mhz"), "100")
        w(os.path.join(dev, "gt", "gt0", "rps_max_freq_mhz"), "1300")
        g = self.run_script()
        self.assertEqual((g["available"], g["util"]), (True, 100.0))

    def test_intel_no_freq_files(self) -> None:
        """An Intel GPU without frequency files is still reported as available, with 0 % load."""
        self.drm_card("card0", "0x8086", device="0x1234")
        g = self.run_script()
        self.assertEqual((g["available"], g["util"]), (True, 0))

    def test_no_gpu(self) -> None:
        """A system without any display GPU returns the empty GPU result (available = False)."""
        self.pci_dev("0000:00:1f.0", "0x8086", "0x060100")
        g = self.run_script()
        self.assertEqual(g, {"available": False, "suspended": False, "name": "", "util": 0,
                             "mem_used": 0, "mem_total": 0, "temp": None})

    def test_missing_roots(self) -> None:
        """Missing sysfs roots do not crash the script; the GPU is reported as unavailable."""
        self.pci = os.path.join(self.tmp.name, "nope"); self.drm = os.path.join(self.tmp.name, "nope2")
        g = self.run_script()
        self.assertFalse(g["available"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
