# Changelog

## Unreleased

### Added

- Choose the 24-hour chart for medium and large widgets in Settings. Temperature is the default.

- Optional local alerts for cold, wind gusts, and rain, with adjustable temperature and gust thresholds and background checks when iOS permits.

## 0.3.0 — 2026-12-20

### Added

- A new app icon featuring Tartu’s Kaarsild bridge, with dark and tinted variants.

- Small, medium, and large Home Screen widgets with shared weather readings and a stale data indicator. Medium and large widgets include a 24-hour temperature chart, and the large widget also shows a timestamped webcam image.

- On-demand 24-hour webcam time-lapse with a link to the weather station when playback is unavailable.

- Full-screen webcam viewing with zoom, pan, reset, and sharing of the original opened frame.

### Fixed

- The Home Screen widget now supports iOS 27.0 and later, matching the app.

- The 24-hour time-lapse now uses WebKit to play the station’s VP9 WebM video on iOS.

### Changed

- The Home Screen now shows “Tartu Ilm” in Estonian and “Tartu Weather” in English.

## 0.2.0 — 2026-12-18

### Added

- Persistent appearance and language settings with system defaults, light and dark modes, and Estonian and English options.
- Weather station webcam with a cached image, local capture time, and a warning when the image is over ten minutes old.
- Interactive chart details with time selection, accessible step controls, and 24-hour statistics.
- Home screen charts with 24-hour summaries, hourly precipitation, downwind arrows, and VoiceOver descriptions.
- Feels-like temperature, dew point, and Tartu sunrise and sunset times for the observation date.

## 0.1.0 — 2026-12-18

### Added

- Current temperature, humidity, pressure, wind speed and direction, and solar irradiance from the University of Tartu Weather Station.
- Observation time in Tartu local time, a downwind arrow, and a warning when readings expire.
- Automatic refresh on opening the app, pull-to-refresh, and a retry button when a request fails.
- Offline access to the last successful observation. Failed requests and older responses leave the latest valid data intact.
- Estonian and English interfaces and a link to the weather station.
