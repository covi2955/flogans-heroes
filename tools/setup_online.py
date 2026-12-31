"""Install the optional GD-EOS runtime. See docs/online-setup.md."""

import argparse
import configparser
import hashlib
import json
import shutil
import subprocess
import tempfile
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RELEASE = "https://github.com/Daylily-Zeleen/GD-EOS/releases/download/v0.8.1/GD-EOS-v0.8.1-min-godot-4.3.zip"
SHA256 = "5745ef526c9e3243ba49fe08eb4783da7f3ae40852da916f031af285c77affe1"
ADDON = Path("addons/gd-eos")
# The bundled editor plugin can abort Godot 4.8 during shutdown. Only load
# the runtime extension and use our Android export plugin in the export copy.
FILES = (
    "LICENSE", "gd-eos.gdextension", "gd-eos.gdextension.uid",
    "bin/linux/libEOSSDK-Linux-Shipping.so", "bin/linux/libgdeos.linux.x86_64.so",
    "bin/windows/libgdeos.windows.x86_64.dll", "bin/windows/EOSSDK-Win64-Shipping.dll",
    "bin/windows/x64/xaudio2_9redist.dll", "bin/android/eossdk-StaticSTDC-release.aar",
    "bin/android/libgdeos.android.arm64.so", "bin/android/libgdeos.android.x86_64.so",
)


def install(project, archive):
    addon = project / ADDON
    marker = addon / ".flogans-version"
    if addon.exists():
        if not marker.is_file() or marker.read_text() != SHA256:
            raise SystemExit(f"Move the existing {addon} aside before installing.")
    else:
        addon.parent.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=addon.parent) as temp:
            if not archive:
                archive = Path(temp) / "gd-eos.zip"
                print(f"Downloading {RELEASE}")
                with urllib.request.urlopen(RELEASE, timeout=90) as src, archive.open("wb") as dst:
                    shutil.copyfileobj(src, dst)
            with archive.open("rb") as handle:
                digest = hashlib.sha256()
                for chunk in iter(lambda: handle.read(1024 * 1024), b""):
                    digest.update(chunk)
                if digest.hexdigest() != SHA256:
                    raise SystemExit("Unexpected GD-EOS checksum. No binaries installed.")
                with zipfile.ZipFile(handle) as package:
                    for path in FILES:
                        package.extract(f"{ADDON.as_posix()}/{path}", temp)
            (Path(temp) / ADDON).rename(addon)
            marker.write_text(SHA256)
    shutil.copyfile(ROOT / "online/eos_directory.gd", addon / "flogans_eos.gd")


def public_config(path):
    # Exported files are readable by players. Never include unrelated keys.
    keys = ("product_id", "sandbox_id", "deployment_id", "client_id", "client_secret")
    try:
        config = configparser.ConfigParser(interpolation=None)
        config.read(path, encoding="utf-8")
        lines = ["[eos]"]
        for key in keys:
            value = json.loads(config["eos"][key])
            if not isinstance(value, str) or not value.strip() or len(value) > 64:
                raise ValueError
            lines.append(f"{key}={json.dumps(value)}")
    except (configparser.Error, KeyError, ValueError):
        raise SystemExit("Check the five quoted game client values in eos.cfg.") from None
    return "\n".join(lines) + "\n"


def configure_presets(path):
    presets = configparser.ConfigParser(interpolation=None)
    presets.optionxform = str
    presets.read(path, encoding="utf-8")
    for name in presets.sections():
        section = presets[name]
        if "platform" not in section:
            continue
        for key, extra in (("include_filter", "eos.cfg,addons/gd-eos/LICENSE"),
                           ("exclude_filter", "addons/android_online/*")):
            current = section.get(key, "").strip('"')
            section[key] = '"' + ",".join(filter(None, (current, extra))) + '"'
        if section["platform"] == '"Android"':
            presets[name + ".options"].update({
                "gradle_build/use_gradle_build": "true",
                "gradle_build/min_sdk": '"26"',
                "permissions/access_network_state": "true",
                "permissions/access_wifi_state": "true",
                "architectures/armeabi-v7a": "false",
                "architectures/x86": "false",
            })
    with path.open("w", encoding="utf-8") as out:
        presets.write(out, space_around_delimiters=False)


def export_copy():
    """Isolate credential packaging and the Gradle preset from normal builds."""
    config = ROOT / "eos.cfg"
    if not config.is_file():
        raise SystemExit("Add eos.cfg containing the public game client settings first.")
    settings = public_config(config)
    project = ROOT / "build/online"
    if project.exists():
        raise SystemExit(f"Move the previous {project} aside before staging a fresh export.")
    paths = subprocess.check_output(["git", "ls-files", "-z"], cwd=ROOT).decode().split("\0")
    project.mkdir(mode=0o700, parents=True)
    (project.parent / ".gdignore").touch()
    for path in paths:
        if path and not path.startswith(("tests/", "tools/", "docs/", "online/")):
            (project / path).parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(ROOT / path, project / path)
    (project / "eos.cfg").write_text(settings, encoding="utf-8")
    configure_presets(project / "export_presets.cfg")
    shutil.copytree(ROOT / "tools/android_online", project / "addons/android_online")
    with (project / "project.godot").open("a", encoding="utf-8") as project_file:
        project_file.write('\n[editor_plugins]\nenabled=PackedStringArray("res://addons/android_online/plugin.cfg")\n')
    return project


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, help="Use a previously downloaded release ZIP.")
    parser.add_argument("--configure-export", action="store_true",
                        help="Stage a new online build project in build/online including eos.cfg.")
    options = parser.parse_args()
    project = export_copy() if options.configure_export else ROOT
    install(project, options.archive)
    print(f'GD-EOS ready. Run godot --headless --path "{project}" --import')


if __name__ == "__main__":
    main()
