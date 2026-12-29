#!/usr/bin/env python3
"""Prepares the Android project after `flutter create` (run by codemagic.yaml).

The repository keeps only lib/, assets/, test/ and pubspec.yaml. On the build
machine `flutter create` generates android/, and this script then applies what
the app needs:

  * Firebase: copies google-services.json and adds the Google Services plugin
  * minSdk 23 (Firebase Auth), NDK 27 (Firebase plugins)
  * core library desugaring (flutter_local_notifications)
  * manifest: app name, notification and boot permissions, reminder receivers
  * release signing from the Codemagic keystore (CM_KEYSTORE_* variables);
    without them the release build falls back to the debug key

Safe to run more than once. Stops with a clear message if the generated files
don't look as expected (a newer Flutter template, say).
"""
import os
import re
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ANDROID = os.path.join(ROOT, "android")
APP_LABEL = "খামারি খাতা"
APP_ID = "com.lopintech.khamarikhata"


def fail(msg):
    sys.exit(f"setup_android.py: {msg}")


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def write(path, text):
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def find(*names):
    for n in names:
        p = os.path.join(ANDROID, n)
        if os.path.exists(p):
            return p
    fail(f"none of {names} found; did `flutter create` run?")


def sub_once(text, pattern, repl, what, flags=0):
    new, n = re.subn(pattern, repl, text, count=1, flags=flags)
    if n == 0:
        fail(f"could not find {what}")
    return new


def google_services():
    src = os.path.join(ROOT, "google-services.json")
    if not os.path.exists(src):
        fail("google-services.json is missing from the project root")
    if APP_ID not in read(src):
        fail(f"google-services.json is not for {APP_ID}")
    shutil.copy(src, os.path.join(ANDROID, "app", "google-services.json"))


def settings_gradle():
    path = find("settings.gradle.kts", "settings.gradle")
    s = read(path)
    if "com.google.gms.google-services" in s:
        return
    kts = path.endswith(".kts")
    line = ('    id("com.google.gms.google-services") version "4.4.2" apply false\n' if kts
            else '    id "com.google.gms.google-services" version "4.4.2" apply false\n')
    s = sub_once(s, r'(\n\s*id\(?\s*"com\.android\.application"[^\n]*\n)', r"\1" + line.replace("\\", "\\\\"),
                 "the com.android.application plugin line in settings.gradle")
    write(path, s)


def app_gradle():
    path = find("app/build.gradle.kts", "app/build.gradle")
    s = read(path)
    kts = path.endswith(".kts")

    if "com.google.gms.google-services" not in s:
        line = '    id("com.google.gms.google-services")\n' if kts else '    id "com.google.gms.google-services"\n'
        # After the Android plugin, where FlutterFire puts it.
        s = sub_once(s, r'(\n\s*id\(?\s*"com\.android\.application"\)?[^\n]*\n)', r"\1" + line,
                     "the com.android.application plugin in app/build.gradle")

    s = sub_once(s, r'minSdk(?:Version)?\s*=?\s*[^\n]+', "minSdk = 23" if kts else "minSdkVersion 23",
                 "minSdk in app/build.gradle")
    if re.search(r'ndkVersion\s*=?\s*[^\n]+', s):
        s = re.sub(r'ndkVersion\s*=?\s*[^\n]+', 'ndkVersion = "27.0.12077973"' if kts else 'ndkVersion "27.0.12077973"', s, count=1)

    if "isCoreLibraryDesugaringEnabled" not in s and "coreLibraryDesugaringEnabled" not in s:
        flag = "        isCoreLibraryDesugaringEnabled = true\n" if kts else "        coreLibraryDesugaringEnabled true\n"
        s = sub_once(s, r'(compileOptions\s*\{\s*\n)', r"\1" + flag, "compileOptions { } in app/build.gradle")
    if "desugar_jdk_libs" not in s:
        dep = ('\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n' if kts
               else "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n")
        s = s.rstrip() + "\n" + dep

    if "CM_KEYSTORE_PATH" not in s:
        if kts:
            signing = '''
    signingConfigs {
        create("release") {
            val ks = System.getenv("CM_KEYSTORE_PATH")
            if (ks != null) {
                storeFile = file(ks)
                storePassword = System.getenv("CM_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("CM_KEY_ALIAS")
                keyPassword = System.getenv("CM_KEY_PASSWORD")
            }
        }
    }
'''
            release = ('signingConfig = if (System.getenv("CM_KEYSTORE_PATH") != null) '
                       'signingConfigs.getByName("release") else signingConfigs.getByName("debug")')
            s = sub_once(s, r'(\n\s*buildTypes\s*\{)', signing.replace("\\", "\\\\") + r"\1",
                         "buildTypes { } in app/build.gradle")
            s = sub_once(s, r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)', release,
                         'signingConfig = signingConfigs.getByName("debug") under release')
        else:
            signing = '''
    signingConfigs {
        release {
            if (System.getenv("CM_KEYSTORE_PATH") != null) {
                storeFile file(System.getenv("CM_KEYSTORE_PATH"))
                storePassword System.getenv("CM_KEYSTORE_PASSWORD")
                keyAlias System.getenv("CM_KEY_ALIAS")
                keyPassword System.getenv("CM_KEY_PASSWORD")
            }
        }
    }
'''
            s = sub_once(s, r'(\n\s*buildTypes\s*\{)', signing + r"\1", "buildTypes { } in app/build.gradle")
            s = sub_once(s, r'signingConfig\s+signingConfigs\.debug',
                         'signingConfig System.getenv("CM_KEYSTORE_PATH") != null ? signingConfigs.release : signingConfigs.debug',
                         "signingConfig signingConfigs.debug under release")

    if APP_ID not in s:
        fail(f"applicationId is not {APP_ID}; run flutter create with --org com.lopintech --project-name khamarikhata")
    write(path, s)


def manifest():
    path = os.path.join(ANDROID, "app", "src", "main", "AndroidManifest.xml")
    s = read(path)
    s = re.sub(r'android:label="[^"]*"', f'android:label="{APP_LABEL}"', s, count=1)
    perms = [
        "android.permission.INTERNET",
        "android.permission.POST_NOTIFICATIONS",
        "android.permission.RECEIVE_BOOT_COMPLETED",
    ]
    for p in perms:
        if p not in s:
            s = sub_once(s, r'(\n\s*<application)', f'\n    <uses-permission android:name="{p}"/>' + r"\1",
                         "<application> in AndroidManifest.xml")
    if "ScheduledNotificationReceiver" not in s:
        receivers = '''
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
'''
        s = sub_once(s, r'(\n\s*</application>)', receivers + r"\1", "</application> in AndroidManifest.xml")
    write(path, s)


def main():
    if not os.path.isdir(ANDROID):
        fail("android/ does not exist; run flutter create first")
    google_services()
    settings_gradle()
    app_gradle()
    manifest()
    signed = "with the Codemagic keystore" if os.environ.get("CM_KEYSTORE_PATH") else "WITH THE DEBUG KEY (no keystore set)"
    print(f"Android project ready; release builds are signed {signed}.")


if __name__ == "__main__":
    main()
