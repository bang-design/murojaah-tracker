#!/usr/bin/env python3
"""
Menerapkan ikon aplikasi resmi Murojaah Tracker ke target Android, iOS, dan Web
setelah `flutter create` dijalankan di CI/CD tanpa bergantung pada library eksternal,
sekaligus memastikan konfigurasi Gradle Android aman dari crash Android Lint.
"""
import json
import os
import re
import shutil
import subprocess

GEN_DIR = os.path.join("assets", "icons", "generated")


def _detect_java_major(java_home):
    java_bin = os.path.join(java_home, "bin", "java")
    if not os.path.isfile(java_bin):
        return 0
    try:
        out = subprocess.check_output(
            [java_bin, "-version"],
            stderr=subprocess.STDOUT,
            text=True,
            timeout=10,
        )
        m = re.search(r'version "(\d+)', out)
        if m:
            return int(m.group(1))
    except Exception:
        pass
    return 0


def _find_jdk21_home():
    # 1. Jika JAVA_HOME saat ini sudah >= 21, gunakan langsung
    cur_home = os.environ.get("JAVA_HOME", "")
    if cur_home and _detect_java_major(cur_home) >= 21:
        return cur_home

    # 2. Cek environment variable bawaan GitHub Actions runner (JAVA_HOME_21_X64 / ARM64)
    for env_key in ("JAVA_HOME_21_X64", "JAVA_HOME_21_ARM64"):
        candidate = os.environ.get(env_key, "")
        if candidate and _detect_java_major(candidate) >= 21:
            return candidate

    # 3. Cek direktori standar /usr/lib/jvm di Linux
    jvm_root = "/usr/lib/jvm"
    if os.path.isdir(jvm_root):
        for entry in sorted(os.listdir(jvm_root), reverse=True):
            if "21" in entry:
                candidate = os.path.join(jvm_root, entry)
                if _detect_java_major(candidate) >= 21:
                    return candidate
    return None


def apply_android_gradle_safeguards():
    android_dir = "android"
    if not os.path.isdir(android_dir):
        return

    # A. Arahkan Gradle ke JDK 21 jika tersedia agar AGP/Lint tidak crash NoSuchMethodError List.removeLast()
    jdk21_home = _find_jdk21_home()
    gradle_props = os.path.join(android_dir, "gradle.properties")
    if jdk21_home and os.path.isfile(gradle_props):
        with open(gradle_props, "r", encoding="utf-8") as f:
            props = f.read()
        if "org.gradle.java.home=" not in props:
            norm_path = jdk21_home.replace("\\", "/")
            suffix = "" if props.endswith("\n") else "\n"
            props += f"{suffix}org.gradle.java.home={norm_path}\n"
            with open(gradle_props, "w", encoding="utf-8", newline="\n") as f:
                f.write(props)
            print(f"Configured Gradle JDK 21 in android/gradle.properties: {norm_path}")

    # B. Nonaktifkan lintVital pada subprojects agar bug CommentDetector di plugin tidak menggagalkan release APK
    kts_path = os.path.join(android_dir, "build.gradle.kts")
    groovy_path = os.path.join(android_dir, "build.gradle")

    if os.path.isfile(kts_path):
        with open(kts_path, "r", encoding="utf-8") as f:
            kts = f.read()
        if "lintVital" not in kts:
            kts += (
                "\nsubprojects {\n"
                "    tasks.configureEach {\n"
                '        if (name.contains("lintVital", ignoreCase = true)) {\n'
                "            enabled = false\n"
                "        }\n"
                "    }\n"
                "}\n"
            )
            with open(kts_path, "w", encoding="utf-8", newline="\n") as f:
                f.write(kts)
            print("Patched android/build.gradle.kts to skip crashing lintVital tasks.")
    elif os.path.isfile(groovy_path):
        with open(groovy_path, "r", encoding="utf-8") as f:
            groovy = f.read()
        if "lintvital" not in groovy.lower():
            groovy += (
                "\nsubprojects {\n"
                "    tasks.configureEach { task ->\n"
                '        if (task.name.toLowerCase(java.util.Locale.ROOT).contains("lintvital")) {\n'
                "            task.enabled = false\n"
                "        }\n"
                "    }\n"
                "}\n"
            )
            with open(groovy_path, "w", encoding="utf-8", newline="\n") as f:
                f.write(groovy)
            print("Patched android/build.gradle to skip crashing lintVital tasks.")


def apply_android():
    res_dir = os.path.join("android", "app", "src", "main", "res")
    src_android = os.path.join(GEN_DIR, "android")
    if not os.path.isdir(res_dir) or not os.path.isdir(src_android):
        return

    for entry in os.listdir(src_android):
        if entry.startswith("mipmap-"):
            dst_mipmap = os.path.join(res_dir, entry)
            os.makedirs(dst_mipmap, exist_ok=True)
            src_mipmap = os.path.join(src_android, entry)
            for fn in os.listdir(src_mipmap):
                shutil.copy2(os.path.join(src_mipmap, fn), os.path.join(dst_mipmap, fn))

    values_dir = os.path.join(res_dir, "values")
    os.makedirs(values_dir, exist_ok=True)
    with open(os.path.join(values_dir, "ic_launcher_background.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<resources>\n'
            '    <color name="ic_launcher_background">#07644B</color>\n'
            '</resources>\n'
        )

    anydpi_dir = os.path.join(res_dir, "mipmap-anydpi-v26")
    os.makedirs(anydpi_dir, exist_ok=True)
    adaptive_xml = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n'
    )
    for xml_name in ("ic_launcher.xml", "ic_launcher_round.xml"):
        with open(os.path.join(anydpi_dir, xml_name), "w", encoding="utf-8") as f:
            f.write(adaptive_xml)
    print("Applied custom Android launcher & adaptive icons.")


def apply_ios():
    appicon_dir = os.path.join(
        "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset"
    )
    src_ios = os.path.join(GEN_DIR, "ios")
    if not os.path.isdir(os.path.dirname(appicon_dir)) or not os.path.isdir(src_ios):
        return

    os.makedirs(appicon_dir, exist_ok=True)
    for fn in os.listdir(src_ios):
        shutil.copy2(os.path.join(src_ios, fn), os.path.join(appicon_dir, fn))

    images = [
        {"size": "20x20", "idiom": "iphone", "filename": "Icon-App-40.png", "scale": "2x"},
        {"size": "20x20", "idiom": "iphone", "filename": "Icon-App-60.png", "scale": "3x"},
        {"size": "29x29", "idiom": "iphone", "filename": "Icon-App-29.png", "scale": "1x"},
        {"size": "29x29", "idiom": "iphone", "filename": "Icon-App-58.png", "scale": "2x"},
        {"size": "29x29", "idiom": "iphone", "filename": "Icon-App-87.png", "scale": "3x"},
        {"size": "40x40", "idiom": "iphone", "filename": "Icon-App-80.png", "scale": "2x"},
        {"size": "40x40", "idiom": "iphone", "filename": "Icon-App-120.png", "scale": "3x"},
        {"size": "60x60", "idiom": "iphone", "filename": "Icon-App-120.png", "scale": "2x"},
        {"size": "60x60", "idiom": "iphone", "filename": "Icon-App-180.png", "scale": "3x"},
        {"size": "20x20", "idiom": "ipad", "filename": "Icon-App-20.png", "scale": "1x"},
        {"size": "20x20", "idiom": "ipad", "filename": "Icon-App-40.png", "scale": "2x"},
        {"size": "29x29", "idiom": "ipad", "filename": "Icon-App-29.png", "scale": "1x"},
        {"size": "29x29", "idiom": "ipad", "filename": "Icon-App-58.png", "scale": "2x"},
        {"size": "40x40", "idiom": "ipad", "filename": "Icon-App-40.png", "scale": "1x"},
        {"size": "40x40", "idiom": "ipad", "filename": "Icon-App-80.png", "scale": "2x"},
        {"size": "76x76", "idiom": "ipad", "filename": "Icon-App-76.png", "scale": "1x"},
        {"size": "76x76", "idiom": "ipad", "filename": "Icon-App-152.png", "scale": "2x"},
        {"size": "83.5x83.5", "idiom": "ipad", "filename": "Icon-App-167.png", "scale": "2x"},
        {"size": "1024x1024", "idiom": "ios-marketing", "filename": "Icon-App-1024.png", "scale": "1x"},
    ]
    contents = {
        "images": images,
        "info": {"version": 1, "author": "xcode"},
    }
    with open(os.path.join(appicon_dir, "Contents.json"), "w", encoding="utf-8") as f:
        json.dump(contents, f, indent=2)
    print("Applied custom iOS AppIcon set.")


def apply_web():
    web_dir = "web"
    src_web = os.path.join(GEN_DIR, "web")
    if not os.path.isdir(web_dir) or not os.path.isdir(src_web):
        return

    web_icons_dir = os.path.join(web_dir, "icons")
    os.makedirs(web_icons_dir, exist_ok=True)
    shutil.copy2(os.path.join(src_web, "favicon.png"), os.path.join(web_dir, "favicon.png"))
    for fn in ("Icon-192.png", "Icon-512.png", "Icon-maskable-192.png", "Icon-maskable-512.png"):
        shutil.copy2(os.path.join(src_web, fn), os.path.join(web_icons_dir, fn))

    manifest_path = os.path.join(web_dir, "manifest.json")
    if os.path.exists(manifest_path):
        try:
            with open(manifest_path, "r", encoding="utf-8") as f:
                manifest = json.load(f)
            manifest["name"] = "Murojaah Tracker"
            manifest["short_name"] = "Murojaah"
            manifest["theme_color"] = "#07644B"
            manifest["background_color"] = "#064B3D"
            with open(manifest_path, "w", encoding="utf-8") as f:
                json.dump(manifest, f, indent=2)
        except Exception:
            pass
    print("Applied custom Web favicon & PWA icons.")


if __name__ == "__main__":
    apply_android()
    apply_android_gradle_safeguards()
    apply_ios()
    apply_web()
