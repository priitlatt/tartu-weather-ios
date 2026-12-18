# TartuWeather development guidelines

These instructions apply throughout the iOS repository. Communicate with the user in Estonian by default. Use English for code identifiers, commit messages, README.md, and AGENTS.md.

## Scope of work

- Check the working tree and read the relevant files before editing. Preserve the user's work in progress.
- When asked to implement a plan step, use the `teosta-samm` skill if available. Read the general guidelines in `var/PLAAN.md` at the repository root, then review the selected step, its prerequisites, and its acceptance criteria.
- If the skill is unavailable, follow the same workflow manually. If the plan is missing and the user supplied only a step number, ask for the step description, prerequisites, and acceptance criteria. For other tasks, follow the user's description.
- Implement only the selected step. If a prerequisite is incomplete, identify it and stop. Repeat a completed step only on request. Release checks may be repeated for each version.
- Keep builds and tests independent of the local `var/` and `.agents/` directories and the Android project.

## Code and user interface

- App sources live in `TartuWeather/`. Use SwiftUI, four-space indentation, PascalCase for types, and camelCase for methods and properties. Prefer `let` and avoid force-unwrapping optionals.
- Declare local view state with `@State private var`. Keep networking, persistence, decoding, and weather calculations separate from views. Use URLSession and Swift Concurrency. Account for the project's default `MainActor` isolation.
- Preserve iPhone and iPad support and the iOS 27.3 deployment target unless the task requires a change. Leave signing and development team settings alone during unrelated work.
- Add user-facing strings to a String Catalog in Estonian and English. Use system text styles and check layouts with longer translations and larger text sizes. Give icon buttons and charts meaningful VoiceOver descriptions.

## Weather data

- When useful, compare behavior with the Android sources in `../tartu_weather_android/app/src/main/java/ee/priitlatt/tartuweather/` and tests in that project's `app/src/test/` directory. Include any required fixtures in the iOS test target's resources.
- Interpret API timestamps as Unix seconds. Display observation times in `Europe/Tallinn` and format numbers using the user's locale. Keep observation and download times distinct.
- Show a dash for missing readings and preserve actual zero values. Check the age of individual sensor readings separately from the age of the overall observation. Wind arrows point in the direction the wind blows toward.
- Keep the last valid observation if a refresh fails. A webcam failure must never prevent weather readings from appearing.

## Verification and completion

1. Use Xcode project tools and check Apple APIs with `DocumentationSearch`. Write unit tests with Swift Testing in `TartuWeatherTests/` and UI tests with XCUIAutomation in `TartuWeatherUITests/`.
2. Use saved responses, a replaceable data source, and a fixed clock in automated tests. Check the live service separately when the task requires it.
3. After code changes, build with `BuildProject` and run the affected tests. For a plan step, also complete all checks specified in that step. For documentation-only changes, verify paths, links, and instructions against the project.
4. Reread the selected section before updating the plan. Mark only that step as `[x]` once the build, tests, and required checks pass. Record the results and any deviations under the step. If verification is incomplete, leave the box unchecked and describe what remains.
5. Review the changes. Summarize the work, verification results, and limitations. Update the README when app capabilities or setup instructions change.
