# Car Studio for iPhone

A SwiftUI dashboard with a MapKit route preview, WebKit browser and audio or YouTube panel. The base project targets iOS 17 or newer and Swift 6. There are no third-party packages. This is development source. It needs an Xcode build, signing and Apple-platform testing before distribution.

## First run on a Mac

1. Unzip the project and open **CarStudio.xcodeproj** in Xcode with Swift 6 and an iOS 17 or newer simulator runtime installed.
2. Select the **PuneDemo** scheme and an iPhone simulator. Run with Command-R. Rotate to landscape with Command-Left or Command-Right. The demo launches the parked dashboard with a Pune map. Its sample origin is central Pune. Map tiles and directions still require network access. The demo has no simulated speed, live directions or vehicle telemetry.
3. Tap **Where to?** to search or select a sample destination. Select another route with the swap button when alternatives exist. The Go action is disabled on sample routes.
4. Tap the music list to import your own audio via Files. To use a simulator, save an audio file in the simulator's Files app first. Tap a track to play it. Use its menu to favorite it or assign a named playlist. Each imported track has one playlist label. The queue is session-only.
5. Tap the red video button and paste a public embeddable YouTube link. Choose **Pin** to display the player in the media panel. Try **Three columns** or **Media focus** in landscape. Narrow panels offer expansion instead of shrinking the player below 200 × 200. Tap the player to start. Individual videos can require the official app.
6. Use the browser address bar for HTTPS pages or searches. The overlapping squares open tabs, shortcuts, bookmarks and history. Use the menu on an open page to pin a shortcut. Private tabs use nonpersistent website storage. Close them to discard their session.
7. The gear menu opens layout, theme, unit, map, trip and privacy settings. For **Custom**, choose the panel order and drag the divider or use the slider. Save more than one arrangement. The arrow icon in a panel expands or restores it.
8. Tap **Demo** to switch to driving view. Use **Parked? → Pune demo** to return in a debug simulator. Simulator demo code is excluded from physical devices and Release builds.

The companion HTML preview can be opened in a normal browser independently of Xcode. It illustrates the concept, uses a schematic sample map and launches web links externally. Add files to test local audio. It does not communicate with the native app or CarPlay.

## Install a development build on your iPhone

1. Choose **CarStudio** rather than the demo scheme. Add your Apple account in Xcode settings. In **Signing & Capabilities**, set a development team for CarStudio and CarStudioWidget. Use automatic signing and a unique app ID. Set the common identifier in a new file named `Config/Local.xcconfig` beside Studio.xcconfig. Do not edit the product IDs independently.

       STUDIO_ID = com.yourdomain.CarStudio

2. Connect and trust the iPhone, turn on Developer Mode if prompted, choose that phone as the run destination and press Command-R. A signing profile must cover both the phone app and its widget. The base app does not request CarPlay, App Groups or WeatherKit entitlements.
3. Use the app while safely parked. Allow precise location while in use and Motion & Fitness. The app starts in driving view. Open **Parked?** and confirm only when safely parked. Motion must report stationary, GPS readings must span at least six seconds and remain recent, and an active CarPlay scene or car audio port prevents unlock. Invalid readings, motion, going to the background or connecting CarPlay can relock the app. If the check fails, verify both permissions, move to a location with better reception while parked and wait. No sensor check proves the vehicle is in Park. Do not interact with the phone while driving.
4. For a real destination, Go hands off to Apple Maps, Google Maps or Waze. Car Studio does not supply turn-by-turn guidance. The map card shows an estimate calculated at selection time. The destination app recalculates the route and applies its own preferences. Trip distance is foreground-only. Elapsed time includes time away from Car Studio.

## Optional integrations

`Config/Studio.xcconfig` reads an ignored `Local.xcconfig`. Keep only settings you actually need. If several features are enabled, put all compilation conditions on a single STUDIO_FEATURES line. Adding a compiler condition does not grant an entitlement.

| Feature | Setup and limits |
| --- | --- |
| YouTube search | Enable YouTube Data API v3 in a Google Cloud project, restrict a client key to this API and your signed iOS bundle ID. Set `YOUTUBE_API_KEY = your_restricted_client_key` locally. Search and duration lookups use quota. Any string in a built app is recoverable. Never put server secrets here. For production, evaluate a quota-controlled backend. Search on YouTube and direct video links are available without this key. |
| YouTube Music | Paste a music.youtube.com URL to save it. Open it via the official app or website. There is no background YouTube player, stream extraction or access to private account data. |
| Apple Music | Enable MusicKit for your App ID, refresh your profile, add MusicKit in Xcode where applicable and set `STUDIO_FEATURES = STUDIO_MUSIC`. Authorize media access. Catalog playback needs a supported account and subscription. The baseline Apple Music link also works without this capability. |
| Weather | Enable WeatherKit for the App ID and app target. Keep the entitlement file generated by Xcode, set STUDIO_APP_RIGHTS to its project-relative path if needed, and include `STUDIO_WEATHER` in STUDIO_FEATURES. Open Settings → Weather to fetch a forecast and source attribution. |
| Trip widget | The small widget shows the date by default. To show the last saved trip, register `group.<your actual app ID>.shared` for both targets. Use `STUDIO_FEATURES = STUDIO_GROUP`, `STUDIO_APP_RIGHTS = Config/Group.entitlements` and `STUDIO_WIDGET_RIGHTS = Config/Group.entitlements`. Rebuild and save a trip. WidgetKit controls refresh timing. |
| Siri | The Shortcuts app exposes driving mode, audio control and opening a saved destination. Try “Start driving with Car Studio”. Set action or place parameters in Shortcuts. These intents need testing on a signed device. |

For multiple capabilities, merge only the **approved** app entitlements into a single local file and direct STUDIO_APP_RIGHTS to that file. The widget keeps only its own App Group. Verify the final signed entitlements before archiving.

## CarPlay audio build

The system owns the vehicle dashboard. The custom three-panel interface stays on iPhone. The included vehicle scene uses an audio list and system Now Playing for imported tracks and authorized streams. Apple decides eligibility. No approval, vehicle video player or custom CarPlay browser is included.

1. Review [Apple's CarPlay documentation](https://developer.apple.com/carplay/) and request the audio entitlement for a qualifying audio app. Refresh the App ID and provisioning profiles after approval. For an audio-only entitlement configuration set these local values.

       STUDIO_APP_INFO = Config/CarPlay.plist
       STUDIO_APP_RIGHTS = Config/Audio.entitlements

2. Build with the CarStudio scheme. Import audio on the phone while parked. In iOS Simulator use the CarPlay external display if available, or Apple's CarPlay Simulator from Additional Tools for Xcode with a compatible iPhone. Confirm Apple authorization and scene registration before relying on the app appearing.
3. Open Car Studio on the vehicle display. Check empty library, favorites, recents, playlists, track selection, Now Playing, interruptions, skip controls, audio route loss, reconnection and return to driving view. Confirm no web or video controls appear on the vehicle. Recheck on supported hardware while stationary.
4. The compatible system widget can be added separately through iPhone Settings → General → CarPlay → vehicle → Widgets on supported systems.

See [CarPlay audio example](https://developer.apple.com/documentation/carplay/integrating-your-audio-app-with-carplay), [YouTube player requirements](https://developers.google.com/youtube/terms/required-minimum-functionality) and [YouTube API policies](https://developers.google.com/youtube/terms/developer-policies).

## Verification and release

Run `./verify-mac.sh` from this directory with Xcode selected as the active developer directory. It runs simulator tests and an unsigned generic iOS Release build. To choose a simulator, set DEVICE_ID to the UDID reported by `xcrun simctl list devices available`. The integration tests use the simulator's app data. Use a dedicated test simulator.

The Linux verification run used Swift 6.1 to type-check StudioCore and execute seven XCTest cases on that shared logic. Both device and simulator source branches were syntax-parsed. The project file, scheme references, property lists, resource paths and asset dimensions were checked separately. The iOS app, widget, integration tests and UI tests still need Xcode compilation and execution. No IPA, signed archive, TestFlight upload or App Store approval is included.

Before release:

- Run the simulator suite and physical-device matrix in TESTING.md. Fix build, concurrency, permission and layout issues before archiving.
- Complete the remaining scope below. Audit accessibility and localization with native speakers. Validate background audio, service terms, attribution, privacy manifests and any API data retention rules. Set the actual support address, terms and privacy policy for your distribution. Review data sent to each provider, browser behavior and iOS backup settings before answering App Privacy questions.
- Use an Apple Developer Program team. Create the matching App Store Connect record. Set an unused build number and select a generic iOS device with the CarStudio scheme. Choose Product → Archive, validate in Organizer, then Distribute App → App Store Connect. Start with an internal TestFlight group. Provide test instructions, approval information for any restricted capabilities, screenshots, age rating and rights declarations before submitting for review.

## Remaining scope

The project implements the central dashboard workflow. The Hindi and Marathi catalog covers selected interface labels. Extended Siri phrases, comprehensive localization, a separate customizable startup and orientation policy, per-provider background settings, live rerouting, a vehicle video category and vehicle hardware telemetry are not implemented. The system handles orientation, automatic appearance and full navigation. The widget provides a date or saved trip summary. Weather refresh is manual. No analytics service, developer credentials, subscription or licensed media is bundled.
