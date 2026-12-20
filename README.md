# Tartu Weather for iOS

Tartu Weather is an iPhone and iPad app in development. It aims to show the latest observations from the [University of Tartu Weather Station](https://meteo.physic.ut.ee/) and how conditions in Tartu have changed over the past 24 hours.

**Current status.** The home screen shows temperature, humidity, pressure, wind speed and direction, solar irradiance, and the observation time in Tartu. The wind arrow points downwind. The app displays cached readings while refreshing and warns when they expire. Pull down to refresh or tap **Try again** after a failed request. The interface is available in Estonian and English.

Open **Settings** with the gear button on the home screen. Appearance can follow the system or use light or dark mode. Language can follow the system or use Estonian or English. Explicit language choices use Estonian or British English date and number formats. Both settings take effect immediately and persist across launches.

The home screen also shows feels-like temperature, dew point, and estimated sunrise and sunset for the observation date in Tartu local time.

When station history is available, the home screen shows 24-hour charts for temperature, hourly precipitation, wind speed, humidity, pressure, and solar irradiance. Lines show averages, shaded bands show the minimum and maximum, and arrows point downwind. Each chart has a text summary for VoiceOver. Missing or malformed history does not prevent current readings from loading.

Tap a chart to see its 24-hour statistics. Tap or drag across the larger chart to inspect a time, use the previous and next buttons, or swipe up or down on the selected reading with VoiceOver. Precipitation is grouped by clock hour in Tartu. A dash indicates missing data. Close the detail view to return to the same scroll position.

The weather station webcam loads independently of the readings. The app caches the last valid image with its capture time in Tartu and flags images older than ten minutes. Pull down to check for a new frame. Tap the image to open it full screen, pinch to zoom, drag to pan, or double-tap to zoom in or reset. Sharing sends the original frame you opened, even after a refresh.

Tap **24-hour time-lapse** to load the video metadata and start playback. The in-app WebKit player streams the station’s WebM video with playback and full-screen controls. If playback fails, open the linked station page and select the 24-hour time-lapse in the camera section.

## Home Screen widget

The app and its widget both require iOS or iPadOS 27.0 or later.

Add **Tartu Weather** from the widget gallery. The small widget shows temperature, humidity, and wind speed. The medium and large widgets also show pressure, the observation time in Tartu, and a 24-hour temperature chart when history is available. The large widget includes the last webcam thumbnail saved by the app and its capture time in Tartu. Open the app to refresh the image. Missing images and history are omitted independently. Tap any size to open the app. A successful app refresh requests a widget update. The widget marks expired readings and can refresh independently when data is missing or stale. iOS controls the actual update schedule.

The app migrates its existing `now.json` cache to the App Group’s `Library/Caches` directory, keeping the newer observation if both files exist.

## Build and run

1. On macOS, open `TartuWeather.xcodeproj` in a version of Xcode that supports the project format and the iOS 27.3 SDK.
2. Select the `TartuWeather` scheme and an iPhone or iPad simulator running version 27.3 or later.
3. Press **⌘R** to run the app. For a physical device, sign in to Xcode with an Apple account, enable automatic signing, and select a development team that can provision the app, widget extension, and test targets under *Signing & Capabilities*. Enable the same App Group (`group.ee.priitlatt.TartuWeather`) for the app and `WeatherWidgetExtension`. Both provisioning profiles must include the group.
4. Press **⌘U** to run the tests. Unit tests in `TartuWeatherTests/` cover decoding, networking, and caching. UI tests in `TartuWeatherUITests/` use a simulated weather source in Debug builds to check both languages, stale readings, and recovery from network errors.

## 0.2.0 verification and limitations

All 57 tests passed on the iPhone 17e simulator (iOS 27.3, 390 × 844 points). It displayed live weather and webcam data in Estonian with light appearance and in English with dark appearance and Accessibility XL text. The accessibility hierarchy exposed the settings button, chart summaries, and capture time.

At large text sizes, chart time labels can crowd together. A dew point just below zero can round to −0.0 °C.

**Pending checks.** Test airplane mode after loading a valid observation and image. With VoiceOver enabled, check spoken chart summaries and adjust the selected time. Physical iPhone and iPad testing remains outstanding. This version has no app extensions or scheduled background tasks.

## Roadmap

| Version | Features |
|---|---|
| 0.1 | Current conditions, manual refresh, and offline access to the last reading |
| 0.2 | 24-hour charts, detailed views, webcam image, and language and appearance settings |
| 0.3 | Webcam zoom and sharing, time-lapse video, and Home Screen widgets |
| 1.0 | Cold, wind, and rain alerts |

## Data sources

| Source | Planned use |
|---|---|
| [Weather observations](https://meteo.physic.ut.ee/api/v1/now) | Latest readings, their age, and 24 hours of historical data |
| [Webcam metadata](https://meteo.physic.ut.ee/api/v1/camera) | Latest frame ID and capture time |
| [24-hour video metadata](https://meteo.physic.ut.ee/webcam/uus/day.json) | Location of the time-lapse video |

## Development

See [AGENTS.md](AGENTS.md) for development guidelines. If your working copy includes `var/PLAAN.md` and the Codex skill in `.agents/skills/teosta-samm/`, run `$teosta-samm 01` to implement a single step. Replace `01` with the step number you want.

The plan and skill are local files and may be absent from a fresh clone. You can build and test the app without them or the Android reference project.
