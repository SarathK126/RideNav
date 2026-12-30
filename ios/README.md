# RideNav for iPhone

A small native app that shows the RideNav web app (https://ridenav-india.netlify.app) and records GPS with the screen locked, using the same `BikeNative` bridge as the Android app. Web updates reach it without a new App Store version.

- `project.yml`: the project, read by XcodeGen. Change `PRODUCT_BUNDLE_IDENTIFIER` to an ID from your Apple Developer account.
- `RideNav/RideRecorder.swift`: background GPS.
- `RideNav/WebViewController.swift`: the web view, the bridge and file saving.

GitHub builds it on every change to `ios/` and keeps an unsigned `.ipa` under the run's Artifacts. Installing on an iPhone needs signing: TestFlight or the App Store need a paid Apple Developer account.

If the web address changes, update `home` in `WebViewController.swift` and `WKAppBoundDomains` in `project.yml`.
