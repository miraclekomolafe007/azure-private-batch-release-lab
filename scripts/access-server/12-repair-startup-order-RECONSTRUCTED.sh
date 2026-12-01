#!/usr/bin/env bash
# RECONSTRUCTED equivalent, not the exact historical script; not run in Azure.
# Removes the documented nss-lookup.target ordering cycle; retains drop-ins.
set -eu
python3 - <<'PY'
from datetime import datetime, timezone
from pathlib import Path
import shutil
import subprocess

unit = "wg-quick@wg0.service"
source_name = subprocess.check_output(
    ["systemctl", "show", unit, "--property=FragmentPath", "--value"],
    text=True,
).strip()
if not source_name:
    raise SystemExit("WireGuard unit fragment not found; stop and inspect.")
source = Path(source_name)
lines = source.read_text().splitlines()
updated = []
section = ""
for line in lines:
    stripped = line.strip()
    if stripped.startswith("[") and stripped.endswith("]"):
        section = stripped
    key, separator, value = line.partition("=")
    if section == "[Unit]" and separator and key.strip() in {"After", "Wants"}:
        if value.rstrip().endswith(chr(92)):
            raise SystemExit("Continued dependency line: review the unit manually.")
        dependencies = value.split()
        if "nss-lookup.target" in dependencies:
            dependencies.remove("nss-lookup.target")
            if dependencies:
                updated.append(key.strip() + "=" + " ".join(dependencies))
            continue
    updated.append(line)

stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
backup = Path("/root") / ("batch-wg-unit-backup-" + stamp)
backup.mkdir(mode=0o700)
shutil.copy2(source, backup / "source-unit.service")
override = Path("/etc/systemd/system/wg-quick@wg0.service")
if override.exists():
    shutil.copy2(override, backup / "previous-instance-override.service")
override.write_text(chr(10).join(updated) + chr(10))
override.chmod(0o644)
print("Saved unit override; existing drop-ins retained.")
print("Backup:", backup)
PY
systemctl daemon-reload
systemctl enable nftables wg-quick@wg0 dnsmasq
systemctl start nftables
systemctl start wg-quick@wg0
systemctl start dnsmasq
systemctl is-active nftables wg-quick@wg0 dnsmasq
