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
