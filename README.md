# Bike trips for Android

The bike trip tracker as an installable Android app (Android 8 or later). It records GPS in a foreground service, so rides continue with the screen locked.

Every push builds `bike-trips.apk` with GitHub Actions. Download it from the run's Artifacts section.

Builds are signed with a temporary key, so a new build cannot install over an old one. Never commit a signing key to this repository.
