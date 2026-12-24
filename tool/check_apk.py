"""Check that each supported ABI contains both the Flutter engine and AOT app."""
from pathlib import Path
import sys
import zipfile

path = Path(sys.argv[1] if len(sys.argv) > 1 else "build/app/outputs/flutter-apk/app-release.apk")
with zipfile.ZipFile(path) as apk:
    broken = apk.testzip()
    if broken:
        sys.exit(f"Corrupt APK entry: {broken}")
    for abi, machine in (("armeabi-v7a", 40), ("arm64-v8a", 183), ("x86_64", 62)):
        for binary in ("libapp.so", "libflutter.so"):
            name = f"lib/{abi}/{binary}"
            if apk.namelist().count(name) != 1:
                sys.exit(f"Missing or duplicate APK entry: {name}")
            with apk.open(name) as entry:
                header = entry.read(20)
            if header[:4] != b"\x7fELF" or int.from_bytes(header[18:20], "little") != machine:
                sys.exit(f"Invalid architecture: {name}")
            print(name, apk.getinfo(name).file_size)
    for asset in ("AndroidManifest.xml", "classes.dex", "assets/flutter_assets/assets/efsana101.png"):
        if not apk.getinfo(asset).file_size:
            sys.exit(f"Empty APK entry: {asset}")
print("APK structure and native libraries OK")
