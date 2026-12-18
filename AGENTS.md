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

## Versioning and releases

- Use `MAJOR.MINOR.PATCH` for `MARKETING_VERSION`. Use a patch release for fixes, a minor release for new features, and a major release for breaking changes after 1.0. Reserve 1.0.0 for the first stable release. Roadmap milestone 0.1 corresponds to 0.1.0.
- Keep the app and test targets in sync. Start `CURRENT_PROJECT_VERSION` at 1 and increment it for each new build distributed to testers or submitted for review. Local builds and ordinary commits do not require a version bump.
- Record user-visible changes in English under `Unreleased` in `CHANGELOG.md`. At release time, move them to a dated section matching the marketing version. Update the README if behavior or setup changed.
- Run the release checks in step 18 when the local plan is available. Record outstanding checks explicitly. Commit the version and release notes together, then create an annotated `vMAJOR.MINOR.PATCH` tag on that commit. Verify the tag resolves to the intended commit. Never move an existing release tag or push changes without explicit authorization.

## Verification and completion

1. Use Xcode project tools and check Apple APIs with `DocumentationSearch`. Write unit tests with Swift Testing in `TartuWeatherTests/` and UI tests with XCUIAutomation in `TartuWeatherUITests/`.
2. Use saved responses, a replaceable data source, and a fixed clock in automated tests. Check the live service separately when the task requires it.
3. After code changes, build with `BuildProject` and run the affected tests. For a plan step, also complete all checks specified in that step. For documentation-only changes, verify paths, links, and instructions against the project.
4. Reread the selected section before updating the plan. Mark only that step as `[x]` once the build, tests, and required checks pass. Record the results and any deviations under the step. If verification is incomplete, leave the box unchecked and describe what remains.
5. Review the changes. Summarize the work, verification results, and limitations. Update the README when app capabilities or setup instructions change.
