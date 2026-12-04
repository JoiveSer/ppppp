"""Generate standard Flutter launchers and configure the background audio plugin."""

import plistlib
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path


ANDROID_NAMESPACE = "http://schemas.android.com/apk/res/android"
ANDROID = "{" + ANDROID_NAMESPACE + "}"


def configure_ios():
    path = Path("ios/Runner/Info.plist")
    with path.open("rb") as source:
        config = plistlib.load(source)
    config["CFBundleDisplayName"] = "Контур"
    config["UIBackgroundModes"] = ["audio"]
    with path.open("wb") as target:
        plistlib.dump(config, target, sort_keys=False)


def configure_android():
    path = Path("android/app/src/main/AndroidManifest.xml")
    ET.register_namespace("android", ANDROID_NAMESPACE)
    manifest = ET.parse(path)
    root = manifest.getroot()
    for permission in (
        "WAKE_LOCK",
        "FOREGROUND_SERVICE",
        "FOREGROUND_SERVICE_MEDIA_PLAYBACK",
    ):
        root.insert(0, ET.Element("uses-permission", {
            ANDROID + "name": "android.permission." + permission,
        }))

    application = root.find("application")
    application.set(ANDROID + "label", "Контур")
    application.find("activity").set(
        ANDROID + "name", "com.ryanheise.audioservice.AudioServiceActivity",
    )
    for component, name, action in (
        ("service", "AudioService", "android.media.browse.MediaBrowserService"),
        ("receiver", "MediaButtonReceiver", "android.intent.action.MEDIA_BUTTON"),
    ):
        attributes = {
            ANDROID + "name": "com.ryanheise.audioservice." + name,
            ANDROID + "exported": "true",
        }
        if component == "service":
            attributes[ANDROID + "foregroundServiceType"] = "mediaPlayback"
        entry = ET.SubElement(application, component, attributes)
        intent = ET.SubElement(entry, "intent-filter")
        ET.SubElement(intent, "action", {ANDROID + "name": action})

    ET.indent(manifest, space="    ")
    manifest.write(path, encoding="utf-8", xml_declaration=True)


def main():
    template = Path(sys.argv[1])
    subprocess.run(
        [
            "flutter", "create", "--no-pub", "--platforms=ios,android",
            "--org", "io.github.joiveser", "--project-name", "kontur_player",
            str(template),
        ],
        check=True,
    )
    for platform in ("android", "ios"):
        shutil.copytree(template / platform, platform)
    shutil.copyfile(template / ".metadata", ".metadata")
    configure_ios()
    configure_android()


if __name__ == "__main__":
    main()
