# RideNav

Records bike rides, runs and walks, works out fuel mileage, and reads pump, bill and dashboard photos.

## Folders
| Folder | What it is |
|---|---|
| `web/` | The web app. Netlify serves this folder as it is. |
| `android/` | The Android app. It shows the web app and records GPS with the screen locked. |
| `firebase/` | Database privacy rules, for when user accounts are switched on. |

`web/index.html` is the single source for both apps: each Android build copies it in.

## Getting the Android app
- Every push builds `ridenav.apk`. Find it under the run's **Artifacts** on the Actions tab.
- A push to `main` with a new `versionName` in `android/app/build.gradle` also puts the APK on the **Releases** page, with notes from `CHANGELOG.md`.
- Builds are signed with a temporary key, so a new build does not install over an old one: back up in Stats, uninstall, install, restore. A permanent key fixes this. Never commit a signing key here.

## Web app on Netlify
In Netlify, open the site, then **Site configuration > Build & deploy > Link repository**, pick this repository and branch `main`. `netlify.toml` already says to publish `web/`. Pull requests then get their own preview links.

## Making a new version
1. Change `web/` or `android/` on a branch and open a pull request.
2. Try the preview link and the APK from that pull request's build.
3. Raise `versionName` and `versionCode`, add a section to `CHANGELOG.md`, and merge into `main`.

## Android download for riders
Each release also copies the APK into `web/`, so anyone can download it from the website at `/ridenav.apk`. The app's Settings shows the link on Android phones.
