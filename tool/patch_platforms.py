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

# Biometric unlock (local_auth) permission.
bio = '<uses-permission android:name="android.permission.USE_BIOMETRIC"/>'
if "USE_BIOMETRIC" not in xml:
    xml = xml.replace("<application", bio + "\n    <application", 1)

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

# local_auth needs the host Activity to be a FlutterFragmentActivity.
for kt in pathlib.Path("android/app/src/main/kotlin").rglob("MainActivity.kt"):
    code = kt.read_text()
    if "FlutterFragmentActivity" not in code:
        code = code.replace(
            "import io.flutter.embedding.android.FlutterActivity",
            "import io.flutter.embedding.android.FlutterFragmentActivity")
        code = code.replace(": FlutterActivity()", ": FlutterFragmentActivity()")
        kt.write_text(code)
        print("MainActivity -> FlutterFragmentActivity")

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

    # local_auth requires Android API 23+.
    text = gradle.read_text()
    if "maxOf(flutter.minSdkVersion, 23)" not in text:
        new = text.replace("minSdk = flutter.minSdkVersion", "minSdk = maxOf(flutter.minSdkVersion, 23)")
        new = new.replace("minSdkVersion flutter.minSdkVersion", "minSdkVersion Math.max(flutter.minSdkVersion, 23)")
        if new != text:
            gradle.write_text(new)
            print(f"{name}: minSdk raised to 23 for biometrics")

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

# ---------------------------------------------------------------------------
# Splash screen: brand navy background with the NUSFIN icon (Android + web).
# ---------------------------------------------------------------------------
SPLASH_BG = "#0B1426"
res = pathlib.Path("android/app/src/main/res")
if res.exists():
    (res / "values").mkdir(exist_ok=True)
    (res / "values" / "splash_colors.xml").write_text(
        f'<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        f'    <color name="splash_background">{SPLASH_BG}</color>\n</resources>\n')
    launch = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<layer-list xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <item android:drawable="@color/splash_background" />\n'
        '    <item><bitmap android:gravity="center" android:src="@mipmap/ic_launcher" /></item>\n'
        '</layer-list>\n')
    for folder in ("drawable", "drawable-v21"):
        target = res / folder / "launch_background.xml"
        if target.parent.exists():
            target.write_text(launch)
    print("Android splash installed")

index = pathlib.Path("web/index.html")
if index.exists() and "nusfin-splash" not in index.read_text():
    html = index.read_text()
    splash = (
        '<style id="nusfin-splash">html,body{background:%s;margin:0}'
        '#nusfin-splash{position:fixed;inset:0;display:flex;align-items:center;justify-content:center}'
        '#nusfin-splash img{width:96px;height:96px;border-radius:22px}</style>' % SPLASH_BG)
    html = html.replace("</head>", splash + "\n</head>", 1)
    html = html.replace("<body>", '<body>\n  <div id="nusfin-splash"><img src="icons/Icon-192.png" alt="NUSFIN"></div>', 1)
    # Flutter paints over the page; remove the splash once the first frame is shown.
    html = html.replace("</body>",
        '<script>window.addEventListener("flutter-first-frame",function(){'
        'var s=document.getElementById("nusfin-splash");if(s)s.remove();});</script>\n</body>', 1)
    index.write_text(html)
    print("Web splash installed")

# ---------------------------------------------------------------------------
# Release signing. When android/key.properties exists (written in CI from the
# ANDROID_KEYSTORE_* secrets) release builds are signed with the upload key;
# otherwise they keep Flutter's default debug signing (test builds only).
# ---------------------------------------------------------------------------
gradle = pathlib.Path("android/app/build.gradle.kts")
if pathlib.Path("android/key.properties").exists() and gradle.exists():
    text = gradle.read_text()
    if "keystoreProperties" not in text:
        text = ("import java.util.Properties\nimport java.io.FileInputStream\n\n"
                "val keystoreProperties = Properties().apply {\n"
                "    load(FileInputStream(rootProject.file(\"key.properties\")))\n}\n\n" + text)
        text = text.replace("    buildTypes {",
            "    signingConfigs {\n"
            "        create(\"release\") {\n"
            "            keyAlias = keystoreProperties[\"keyAlias\"] as String\n"
            "            keyPassword = keystoreProperties[\"keyPassword\"] as String\n"
            "            storeFile = file(keystoreProperties[\"storeFile\"] as String)\n"
            "            storePassword = keystoreProperties[\"storePassword\"] as String\n"
            "        }\n    }\n\n    buildTypes {", 1)
        text = text.replace('signingConfig = signingConfigs.getByName("debug")',
                            'signingConfig = signingConfigs.getByName("release")')
        gradle.write_text(text)
        print("Release signing configured")
else:
    print("No key.properties — release build uses debug signing (not for Play Store)")
