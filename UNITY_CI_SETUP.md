# Unity Android CI setup

The game2 repository contains the Unity 6.0.75f1 project. GitHub Actions can build its Android ARM64 test APK after Unity is activated.

## One-time setup (Unity Personal)

1. On your own computer, open Unity Hub and sign in to your Unity account.
2. In Unity Hub > Preferences/Settings > Licenses, activate Get a free Personal license.
3. Locate the generated Unity_lic.ulf file:
   - Windows: C:\ProgramData\Unity\Unity_lic.ulf
   - macOS: /Library/Application Support/Unity/Unity_lic.ulf
   - Linux: ~/.local/share/unity3d/Unity/Unity_lic.ulf
4. In this GitHub repository, open Settings > Secrets and variables > Actions and add:
   - UNITY_LICENSE: the complete text content of Unity_lic.ulf
   - UNITY_EMAIL: the email address for your Unity account
   - UNITY_PASSWORD: your Unity account password
5. Never put these values in source files, issues or commits. Do not send them in chat.
6. After the three secrets are saved, open Actions > Mirror source and build 3D Driving APK > Run workflow.

GameCI's current Personal-license instructions require the .ulf content plus the Unity email and password. The workflow deliberately skips the build when those secrets are absent; it will not report a fake APK success.

## Output

A successful run uploads 3D-Driving.apk as the 3d-driving-android-apk workflow artifact. It is a test/debug build, not a Play Store release.
