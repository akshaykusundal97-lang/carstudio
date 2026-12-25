# Device acceptance checklist

These are follow-up checks for Xcode and signed devices. Do not run driving scenarios on public roads. Use simulated input or stationary equipment.

| Area | Procedure | Expected outcome |
| --- | --- | --- |
| Launch | Clean install and decline permissions, then restart | Driving view. Parked tools remain unavailable. Permission recovery link works. |
| Safety | Test stationary samples, a single sample, stale location, motion, denied access, car audio and backgrounding | Only a confirmed stationary interval unlocks. Loss of eligibility dismisses entertainment. Disconnecting cannot unlock it. |
| Panels | Use PuneDemo on SE, standard and Max simulators in both orientations. Test large text, VoiceOver, light and dark modes, theme choices, custom size and order | Buttons remain reachable. Reopening restores saved layouts. |
| Browser | Open two normal tabs and a private one. Expand, rotate, return, navigate, delete data and restart | Normal tabs retain pages across layout changes. Private browsing adds no history. Clearing closes tabs. |
| Routes | Test Pune search and alternates, a missing fix, offline mode and a real destination with each provider | Errors are readable. Demo never starts live directions. Directions open in the selected provider. |
| Local audio | Import two audio files, favorite one, assign playlist, skip, pause, seek, repeat, change layouts and disconnect headphones | No layout-triggered restart. Route loss pauses audio. Metadata reflects current selection. |
| Online services | Try invalid key, no quota, denied MusicKit, embedded playback blocked and unavailable weather | Clear errors and provider handoff where available. No hidden video playback after a mode change. |
| Device | Test a call, Siri, screen lock, AirPlay, Bluetooth and connection loss | Audio interruptions recover only where appropriate. Private controls are inaccessible in driving mode. |
| Persistence | Save and remove a trip, clear all app data and restart | Saved data and imported copies are deleted. Original files remain. Confirm app group widget refresh if enabled. |
| CarPlay | Test an approved audio build with simulator and a supported vehicle while stationary | Lists respect limits. Media controls and reconnect work. No browser, video or custom three-panel display appears. |
| Release | Inspect a Release archive, permissions, privacy declarations, signed capabilities and debug flags | Demo mode is absent. Profiles contain only required capabilities. |
