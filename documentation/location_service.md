# Location Service (mobile app)

`LocationService` (`guardup/lib/core/services/location/location.service.dart`) is
the only place the app talks to the device location. It is backed by the
`geolocator` plugin (`GeolocatorLocationService`) and registered in
`core/di/injection_container.dart`. State holders take it through their
constructor; widgets never call it.

Plugin types stay inside `geolocator_location.service.dart`. Callers use:

| Type | Meaning |
|---|---|
| `LocationPermissionLevel` | OS permission: `denied`, `deniedForever`, `whileInUse`, `always`, `unknown` |
| `LocationAccess` | GPS switch + permission: `serviceDisabled`, `denied`, `deniedForever`, `granted`, `grantedAlways` (with `needsLocationSettings` / `needsAppSettings`) |
| `LocationPrecision` | `precise` / `approximate` (Android 12+, iOS 14+) |
| `AppLocation` | One fix: lat/lng, timestamp, accuracy, altitude, speed (m/s), heading, floor, `isMocked`. Values the device did not report are `null`. Helpers (`speedKmh`, `isMoving`, `age`) in `core/extensions/app_location.extension.dart`. |
| `LocationRequestConfig` | accuracy, distance filter, time limit, Android interval, optional `BackgroundLocationConfig`. Presets: `currentFix`, `tracking`. |
| `LocationException` | Extends `ApiException`, with `reason: LocationFailure`. Goes through `asyncHandler` unchanged; `context.apiErrorText` shows its message. |

## Methods

| Group | Method | Dialog? |
|---|---|---|
| Status | `isServiceEnabled`, `watchServiceEnabled`, `checkPermission`, `checkAccess`, `checkPrecision` | never |
| Requests | `requestPermission` (while in use), `requestAlwaysPermission`, `requestPrecise(purposeKey)`, `ensureAccess({always, request})` | yes |
| Settings | `openLocationSettings` (GPS), `openAppSettings` (permissions) | – |
| Position | `getCurrentLocation`, `getLastKnownLocation`, `getBestLocation(maxAge, maxAccuracyMeters)`, `watchLocation` | `getCurrentLocation` / `getBestLocation` may ask |
| Geometry | `distanceBetween` (m), `bearingBetween` (°) | – |

`ensureAccess` never throws for a refusal: it returns the `LocationAccess` for the UI
to act on. Reads (`getCurrentLocation`, stream errors) throw `LocationException`.

## Platform setup

Done (foreground location):

- Android `AndroidManifest.xml`: `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`.
- iOS `Info.plist`: `NSLocationWhenInUseUsageDescription`.

**Not done: background ("always") location.** It brings store review requirements
(Google Play background-location declaration and video; App Store justification), so
add it only when a feature needs it, such as live guard tracking during a booking:

- Android: `ACCESS_BACKGROUND_LOCATION`, `FOREGROUND_SERVICE`,
  `FOREGROUND_SERVICE_LOCATION`. Pass a `BackgroundLocationConfig` to
  `watchLocation`; the OS shows its notification while tracking. Android 11+
  never shows an "always" dialog: `requestAlwaysPermission` returns `whileInUse`,
  and the user must pick "Allow all the time" in `openAppSettings`.
- iOS: `NSLocationAlwaysAndWhenInUseUsageDescription` and `UIBackgroundModes` →
  `location`. Without the key, `requestAlwaysPermission` throws
  `LocationFailure.permissionNotConfigured`. The service only enables iOS background
  updates when a `BackgroundLocationConfig` is passed; the plugin's default (on)
  crashes without `UIBackgroundModes`.
- `requestPrecise` needs `NSLocationTemporaryUsageDescriptionDictionary` with the
  purpose key.

A Flutter stream stops when Android kills the app. Tracking after the app is closed
would need a background service package.

## Customer position

`CustomerLocationCubit` (`features/customer/bloc/customer_location/`, app-level,
provided in `app/app.dart`) holds the signed-in customer's position for sorting
bodyguards by distance. The customer home and All Bodyguards screens call
`resolve()` when they open:

1. `ensureAccess()`: shows the permission dialog the first time.
2. Granted: `getBestLocation(maxAge: 10 min)` with medium accuracy and a 10 s limit.
3. Refused, GPS off, or no fix: `NetworkLocationService.locate()`, an approximate
   position from the device's IP address (Google Geolocation API,
   `considerIp: true`, using the app's `GOOGLE_PLACES_API_KEY`). **The Geolocation
   API must be enabled on that key in Google Cloud**; otherwise it returns `null`.
4. Neither: the state is a failure; lists load without distances (featured →
   rating).

A position is reused for 15 minutes (`resolve(force: true)` refreshes it).
`state.access` keeps the last permission result for "Turn on GPS" / "Open settings"
prompts.

## Default service area for a new bodyguard

`CurrentPlaceService` (`core/services/location/current_place.service.dart`, a
singleton in `core/di/injection_container.dart`) returns the device's current place
as a `GeoPlace` (address + coordinates). It uses the same steps as the customer
position (permission → `getBestLocation`, else `NetworkLocationService.locate()`),
then `AddressSearchService.reverseGeocode` for the address (Google, then
Nominatim, then plain `lat, lng` text). It never throws; it returns `null` when no
position is found.

`GuardProfileBloc` calls it when a **self-registered** guard submits the
complete-profile form (`AccountOwner`) and has no service area yet (no
`bodyguards.address` / `latitude`, and none in the request). The place is written
as `bodyguards.address`, `latitude` and `longitude` with the profile. When no
position is found, registration continues without a service area. Guards change it
later in Key Details. Company-managed bodyguards (added by a company) do not get one.

## Testing

`test/core/location_service_test.dart` replaces `GeolocatorPlatform.instance` with
a mock (dev dependencies `geolocator_platform_interface`,
`plugin_platform_interface`). Blocs that use the service should mock
`LocationService` instead.
