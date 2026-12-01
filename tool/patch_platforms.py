"""Patch the generated AndroidManifest (run in CI after `flutter create`).

Adds the INTERNET permission (release builds) and the deep link used by
Supabase email links / OAuth: emeraldfinance://login-callback
"""
import pathlib
import sys

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
xml = manifest.read_text()

perm = '<uses-permission android:name="android.permission.INTERNET"/>'
if perm not in xml:
    xml = xml.replace("<application", perm + "\n    <application", 1)

if "emeraldfinance" not in xml:
    intent = """            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="emeraldfinance" android:host="login-callback" />
            </intent-filter>
        </activity>"""
    if "</activity>" not in xml:
        sys.exit("MainActivity not found in manifest")
    xml = xml.replace("        </activity>", intent, 1) if "        </activity>" in xml \
        else xml.replace("</activity>", intent, 1)

manifest.write_text(xml)
print("AndroidManifest patched")

# Android lint crashes on some plugin sources (lintVital, release builds).
# Lint is not needed for CI artifact builds, so skip it for release.
for name, block in (
    ("build.gradle.kts", "    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }\n"),
    ("build.gradle", "    lint {\n        checkReleaseBuilds false\n        abortOnError false\n    }\n"),
):
    gradle = pathlib.Path("android/app") / name
    if not gradle.exists():
        continue
    text = gradle.read_text()
    if "checkReleaseBuilds" not in text:
        text = text.replace("android {\n", "android {\n" + block, 1)
        gradle.write_text(text)
        print(f"{name}: release lint disabled")

# ---------------------------------------------------------------------------
# App display name ("NUSFIN") for Android launcher and the web app.
# Internal package ids stay emerald_finance / com.emeraldfinance.
# ---------------------------------------------------------------------------
import json
import re

APP_NAME = "NUSFIN"

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
xml = manifest.read_text()
xml = re.sub(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', xml, count=1)
manifest.write_text(xml)

index = pathlib.Path("web/index.html")
if index.exists():
    html = index.read_text()
    html = re.sub(r"<title>.*?</title>", f"<title>{APP_NAME}</title>", html, flags=re.S)
    html = re.sub(r'(name="apple-mobile-web-app-title" content=")[^"]*"', rf'\g<1>{APP_NAME}"', html)
    html = re.sub(r'(name="description" content=")[^"]*"', r'\g<1>NUSFIN by Nusawara — Finance Made Simple."', html)
    index.write_text(html)

web_manifest = pathlib.Path("web/manifest.json")
if web_manifest.exists():
    data = json.loads(web_manifest.read_text())
    data["name"] = APP_NAME
    data["short_name"] = APP_NAME
    data["description"] = "NUSFIN by Nusawara — Finance Made Simple."
    data["theme_color"] = "#059669"
    data["background_color"] = "#0B1426"
    web_manifest.write_text(json.dumps(data, indent=2))

print("App name set to", APP_NAME)

# ---------------------------------------------------------------------------
# Launcher / web icons from tool/branding (generated from the NUSFIN logo).
# ---------------------------------------------------------------------------
import shutil

brand = pathlib.Path("tool/branding")
for density in ("mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"):
    target = pathlib.Path(f"android/app/src/main/res/mipmap-{density}/ic_launcher.png")
    if target.parent.exists():
        shutil.copyfile(brand / "android" / f"ic_launcher_{density}.png", target)

if pathlib.Path("web").exists():
    pathlib.Path("web/icons").mkdir(exist_ok=True)
    for name in ("Icon-192.png", "Icon-512.png", "Icon-maskable-192.png", "Icon-maskable-512.png"):
        shutil.copyfile(brand / "web" / name, pathlib.Path("web/icons") / name)
    shutil.copyfile(brand / "web" / "favicon.png", "web/favicon.png")

print("Icons installed")

# Legal pages (required by Google OAuth branding): web/legal/*.html
if pathlib.Path("web").exists():
    shutil.copytree(brand / "web" / "legal", "web/legal", dirs_exist_ok=True)
    print("Legal pages installed")
