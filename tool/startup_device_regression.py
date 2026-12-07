"""Opt-in ADB startup regression. Requires an unlocked, idle test device.

Closes unsaved UI with force-stop/Back; never clears app data or bypasses lock.
Only boolean screen markers are reported, never screen text or personal data.
"""

import argparse
import subprocess
import time
import xml.etree.ElementTree as ET

PACKAGE = "com.iarash.planact"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--serial", required=True)
    parser.add_argument("--cycles", type=int, default=3)
    args = parser.parse_args()

    def adb(*command):
        return subprocess.run(
            ["adb", "-s", args.serial, *command],
            check=True, capture_output=True, timeout=20,
        ).stdout.decode("utf-8", errors="replace")

    def launch():
        adb("shell", "am", "start", "-n", f"{PACKAGE}/.MainActivity")

    def screen():
        path = "/data/local/tmp/planact-startup-regression.xml"
        dumped = adb("shell", "uiautomator", "dump", path)
        if "dumped to:" not in dumped:
            return False, False
        raw = adb("shell", "cat", path)
        adb("shell", "rm", path)
        start = raw.find("<?xml")
        end = raw.rfind("</hierarchy>")
        if start < 0 or end < 0:
            return False, False
        tree = ET.fromstring(raw[start:end + len("</hierarchy>")])
        texts = " ".join(
            node.get("text", "") + " " + node.get("content-desc", "")
            for node in tree.iter()
            if node.get("package") == PACKAGE
        )
        failed = "آماده‌سازی امن اطلاعات ممکن نشد" in texts
        ready = "امروز" in texts
        return failed, ready

    def wait_ready(label):
        deadline = time.monotonic() + 65
        while time.monotonic() < deadline:
            failed, ready = screen()
            if failed:
                raise AssertionError(f"{label}: startup error visible")
            if ready:
                print(f"{label}: ready", flush=True)
                return
            time.sleep(1)
        raise AssertionError(f"{label}: not ready (device unlock may be required)")

    adb("shell", "am", "force-stop", PACKAGE)
    launch()
    wait_ready("cold")
    pid = adb("shell", "pidof", PACKAGE).strip()
    for cycle in range(args.cycles):
        adb("shell", "input", "keyevent", "4")
        time.sleep(2)
        launch()
        wait_ready(f"reopen-{cycle + 1}")
        if adb("shell", "pidof", PACKAGE).strip() != pid:
            raise AssertionError("Process changed: same-process regression not exercised")
        # The former exclusive admission failure takes up to 30 seconds. Do not
        # accept a transient old frame as evidence of a successful reopen.
        time.sleep(32)
        wait_ready(f"stable-{cycle + 1}")
    adb("shell", "am", "force-stop", PACKAGE)
    launch()
    wait_ready("cold-after-cycles")
    print("PASS: cold and same-process root Back/reopen", flush=True)


if __name__ == "__main__":
    main()
