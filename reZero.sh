#!/usr/bin/env bash
set -euo pipefail

DRY=1
DEVICE=""
if [[ "${1:-}" == "--live" ]]; then DRY=0; shift; fi
if [[ -z "${1:-}" ]]; then
  echo "Usage: $0 [--live] /dev/sdX or /dev/nvme0n1"; exit 1
fi
DEVICE="$1"
echo "Detected device: $DEVICE"
lsblk -o NAME,SIZE,MODEL,TYPE,MOUNTPOINT "$DEVICE" || true

read -p "Type YES to confirm you own this device and want to proceed: " CONF
if [[ "$CONF" != "YES" ]]; then echo "Aborting"; exit 1; fi

# detect NVMe vs SATA
if [[ "$(basename $DEVICE)" =~ ^nvme ]]; then
  echo "NVMe device: recommend nvme format (cryptographic erase)."
  if (( DRY==0 )); then
    echo "Running: sudo nvme format $DEVICE -s 1"
    sudo nvme format "$DEVICE" -s 1
  else
    echo "[DRY] nvme format $DEVICE -s 1"
  fi
else
  # assume ATA/SATA
  echo "SATA/HDD/SSD detected. Checking if hdparm available..."
  if command -v hdparm >/dev/null; then
    echo "Would run hdparm secure erase (requires setting password & unlocking)."
    if (( DRY==0 )); then
      # WARNING: the next lines are dangerous and vary by vendor. Please read hdparm docs.
      sudo hdparm --user-master u --security-set-pass PASS "$DEVICE"
      sudo hdparm --user-master u --security-erase PASS "$DEVICE"
    else
      echo "[DRY] hdparm --user-master u --security-set-pass PASS $DEVICE"
      echo "[DRY] hdparm --user-master u --security-erase PASS $DEVICE"
    fi
  fi
fi

echo "After-wipe verification sample (read first 4K and hash):"
if (( DRY==0 )); then
  sudo dd if="$DEVICE" bs=4096 count=1 skip=0 2>/dev/null | sha256sum
else
  echo "[DRY] dd if=$DEVICE bs=4096 count=1 | sha256sum"
fi

