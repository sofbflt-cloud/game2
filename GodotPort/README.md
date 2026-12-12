# 3D Driving Simulator — Android Port

This directory contains a phone-installable Godot version of the driving game. The original Unity project remains in the repository unchanged.

## Build

GitHub Actions builds an ARM64 Android APK from this folder using the official Godot 4.5.1 export templates. No Unity license or Unity Hub is required for this port.

Open **Actions → Build Godot Android APK** and download the APK artifact, or use the prerelease attached to the workflow when publishing succeeds.

This is a Godot port, not a Unity player build. It implements a playable mobile city-driving prototype with touch controls, a chase camera, speed HUD, checkpoints and rewards.
