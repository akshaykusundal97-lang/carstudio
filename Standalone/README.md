# Car Studio standalone device build

This edition uses Objective-C, UIKit, WebKit and MapKit and runs separately from the SwiftUI project. It targets iPhones running iOS 17 or later. Run `bash build-mac.sh` in this folder with Xcode and Python 3 to package an unsigned device build. Both the app and its Find in Car Studio extension need provisioning and signing to install.

The dashboard opens on a map. Search for a place and use the directions arrow to open Apple Maps. While safely parked, choose Parked?, allow Location and Motion & Fitness, wait for stationary readings, then confirm. Web, YouTube, YouTube Music and local audio controls are available on the parked dashboard. Playback and sign-in depend on the sites’ support for embedded browsers. The parked check relies on location and motion readings and cannot determine the gear position. Avoid using the phone while driving.

Share plain text such as a street address from another app to Find in Car Studio, then tap the search field and Search to see a map. This edition has no CarPlay entitlement or WidgetKit widget. It has been statically checked only. The Actions workflow builds the separate SwiftUI project.
