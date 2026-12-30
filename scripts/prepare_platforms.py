#!/usr/bin/env python3
"""Generates android/ and ios/ and applies the app's settings (run by codemagic.yaml).

The repository holds only lib/, assets/, test/ and pubspec.yaml; the platform
folders are generated on the build machine:

  1. `flutter create` for Android and iOS (existing files are kept). The iOS
     folder is needed by the icon step even though only the APK is built.
  2. Android settings: scripts/android_setup.py (Firebase, minSdk, signing,
     notification permissions and icon).
  3. .env for `--dart-define-from-file=.env`, filled from the Codemagic
     environment group (GOOGLE_WEB_CLIENT_ID is optional).
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import android_setup  # noqa: E402

# Values passed to the app at build time, if set in the environment.
DART_DEFINES = ["GOOGLE_WEB_CLIENT_ID"]


def run(cmd):
    print("+", " ".join(cmd), flush=True)
    subprocess.run(cmd, cwd=ROOT, check=True)


def write_env():
    lines = ["APP_BUILD=release"]
    for key in DART_DEFINES:
        value = os.environ.get(key, "").strip()
        if value:
            lines.append(f"{key}={value}")
    with open(os.path.join(ROOT, ".env"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print("Wrote .env with:", ", ".join(l.split("=")[0] for l in lines))


def main():
    run(["flutter", "create", "--org", "com.lopintech", "--project-name", "khamarikhata",
         "--platforms", "android,ios", "."])
    android_setup.main()
    write_env()


if __name__ == "__main__":
    main()
