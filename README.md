# Safe Hands for iOS

Native SwiftUI driver app for iPhone. It connects directly to the Safe Hands API; it does not embed the PWA or a browser view. The app opens directly into Pickups without bottom navigation. The initials button opens the driver profile. Screens and confirmation sheets follow the device’s light or dark appearance.

## Open and install on iPhone

1. Open `Safe Hands.xcodeproj` in Xcode.
2. Select the **Safe Hands** scheme and your connected iPhone.
3. Under **Signing & Capabilities**, select your Apple developer team.
4. Unlock the iPhone, trust this Mac if prompted, and press **Run**.

The target supports iOS 16 and later. For a connected device, install its iOS platform support from Xcode **Settings → Components** if Xcode reports it missing.

## API configuration

The default API base URL is `https://d7bz6uldwyvll.cloudfront.net`, matching the current PWA production configuration. To use another API, add `SAFEHANDS_API_BASE_URL` to the **Safe Hands → Run → Arguments → Environment Variables** scheme settings. The value must be an HTTPS origin without a trailing API path.

The app signs drivers in with `POST /user/login`, confirms the session with `GET /user/me`, and refreshes expired access tokens through `POST /user/refresh`. Access and refresh tokens are kept in the iOS Keychain. Login checks for the `driver` role claim.

The native client currently uses:

- `GET /drivers/list_assigned_rides` for Home and Trips.
- `POST /drivers/change_ride_status/{ride_id}` for ride outcomes.
- `POST /drivers/report_client_incident/{ride_id}` and `POST /drivers/report_driver_incident/{driver_id}` for incident reports.
- `GET /drivers/list_route_runs`, `GET /drivers/list_drivers`, and `GET /vehicles/get_vehicle/{vehicle_id}` for vehicle and profile details.

## Source layout

- `Safe Hands/Safe_HandsApp.swift` — app entry point.
- `Safe Hands/ContentView.swift` — authenticated app flow and native navigation stack.
- `Safe Hands/LoginView.swift` — native driver sign-in.
- `Safe Hands/DriverViews.swift` — Home, Trips, Vehicle, Profile, ride details, and shared native components.
- `Safe Hands/APIClient.swift` — API requests, bearer auth, error decoding, and refresh.
- `Safe Hands/KeychainStore.swift` — secure token persistence.
- `Safe Hands/SessionStore.swift` — authenticated driver state and API-backed data refresh.
- `Safe Hands/Models.swift` — API response/request types.
- `Safe Hands/AppConfiguration.swift` — environment-configurable API origin.
- `Safe Hands/Assets.xcassets` — app icon and accent color.

The app needs internet access and a valid backend driver account. No backend credentials are bundled. Features without a supported backend contract are not silently written to local demo storage.

## Pickup design
The native Pickups tab uses scheduled cards, inline expandable actions, closed ride summaries, and native confirmation sheets. Cancellation collects a reason; completion and no-show send a descriptive API reason when the optional note is blank. Passenger names use `client_name` when supplied; missing names display Passenger rather than a raw ID.

Assigned rides are fetched across all pages. API query parameters are preserved separately from the URL path. Pickup loading failures display a Retry action.
