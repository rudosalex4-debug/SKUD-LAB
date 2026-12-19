import hashlib
import re
import subprocess
import sys
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
images = root / "images"
iso = "proxmox-ve_9.3-1.iso"
fw = "skud-opnsense.img.bz2"
debian = "skud-debian.part"
base = "https://cloud.debian.org/images/cloud/trixie/latest"
cloud = "debian-13-genericcloud-amd64.qcow2"
iso_hash = "cc4fc97b9ac3a5712ad5b665195753571923a18e11f5c2ebb113fdc29a50bd36"


def download(url, target):
    print("Скачиваю", target.name, flush=True)
    subprocess.run(["curl.exe", "-fL", "--retry", "3", "--connect-timeout", "20",
                    "--proto", "=https", "--progress-bar", "-o", str(target), url], check=True)


def digest(path, algorithm):
    h = hashlib.new(algorithm)
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def ensure(name, url, expected=None, algorithm="sha256"):
    target = images / name
    if target.is_file() and target.stat().st_size:
        return

    temp = images / (name + ".download")
    download(url, temp)
    if not temp.stat().st_size:
        raise SystemExit("Пустой файл " + name)
    if expected is not None:
        if digest(temp, algorithm) != expected:
            raise SystemExit(f"Не совпала сумма {algorithm} для {name}. Повтори загрузку.")
        print(name, algorithm, "OK")
    temp.replace(target)


def prepare():
    images.mkdir(exist_ok=True)
    ensure(iso, "https://enterprise.proxmox.com/iso/" + iso, iso_hash)
    ensure(fw, "https://pkg.opnsense.org/releases/26.7/OPNsense-26.7-nano-amd64.img.bz2")

    disk = images / debian
    if disk.is_file() and disk.stat().st_size:
        return

    sums = images / "sums.download"
    download(base + "/SHA512SUMS", sums)
    lines = sums.read_text(encoding="utf-8-sig").splitlines()
    sums.unlink()
    for line in lines:
        fields = line.split()
        if len(fields) == 2 and fields[1].lstrip("*") == cloud and re.fullmatch("[0-9a-fA-F]{128}", fields[0]):
            ensure(debian, base + "/" + cloud, fields[0].lower(), "sha512")
            return
    raise SystemExit("В SHA512SUMS нет суммы для " + cloud)


def bundle():
    target = root / "SKUD-LAB-Full.zip"
    if target.exists():
        raise SystemExit("Готовый ZIP уже существует. Перенеси его перед новой сборкой.")
    files = (root / "lib/files.txt").read_text(encoding="utf-8").splitlines()
    files += ["images/" + name for name in (iso, fw, debian)]
    temp = root / "SKUD-LAB-Full.zip.download"
    with zipfile.ZipFile(temp, "w") as archive:
        for name in files:
            archive.write(root / name, "SKUD-LAB/" + name)
        archive.writestr("SKUD-LAB/vms/", b"")
    temp.rename(target)
    print(target)


if __name__ == "__main__":
    prepare()
    if "--bundle" in sys.argv:
        bundle()
