# iKawn Mirror for iOS

Anyone can install MirrorSDK and integrate it into personal, commercial or client apps under the [iKawn Terms of Use](https://ikawn.com/terms-and-conditions/). No separate SDK agreement, invitation or paid plan is required to install it.

The sample starts in preview mode. Live try-ons use your backend’s Platform API key and existing credits. Standard API pricing, limits and recording preferences apply. The sample uses Standard at 720p.

## Start here

This package includes the compiled Swift framework, an Xcode sample and [third-party notices](Binary/THIRD_PARTY.md). See the [SDK licence](LICENSE) for usage and redistribution restrictions.

### Try the sample

```sh
git clone https://github.com/ikawn/mirror-ios-sdk.git
cd mirror-ios-sdk
open Example/MirrorWardrobe.xcodeproj
```

The sample starts in preview mode. Connect your backend as described below to run live sessions.

### Add MirrorSDK to an existing iOS app

In Xcode, choose **File > Add Package Dependencies**. Enter `https://github.com/ikawn/mirror-ios-sdk.git`, select exact version `1.0.0` and link `MirrorSDK`. Use either the remote package or the local package in `Binary` in any one project.

The device and Simulator builds target iOS 16 and later. There is no native macOS target. The live Simulator test used a simulated camera feed. Check startup time, playback continuity and recovery with your actual camera and display before any client demonstration.

## Connect your backend

Authenticate your shopper, enforce your own access and usage limits, and create one session per Start. Keep the Platform API key on the server. The app supplies a UUID for each attempt. Bind that UUID to the authenticated user, reuse it for retries and never share a session between users.

```http
POST https://api.ikawn.com/v1/sessions
Authorization: Bearer <server-side Platform key>
Idempotency-Key: <request UUID>
Content-Type: application/json

{"capability":"tryon","model":"mirror-1","resolution":"720p","queue":true}
```

Return the successful session JSON to that user over HTTPS with Cache-Control set to no-store. Preserve id, session_token, status, control_format and transport_handshake. Keep credentials out of logs, analytics and app storage. Retain the session ID on the server for reconciliation.

## Run Mirror Wardrobe

1. Open Example/MirrorWardrobe.xcodeproj in Xcode. Keep Binary beside Example. Select your signing team, choose your bundle identifier and allow Swift Package Manager to resolve dependencies.
2. In MirrorWardrobeApp.swift, replace the default preview with your authenticated network client. The example below assumes your app implements createMirrorSession to return the response bytes from the backend above.

```swift
WindowGroup {
    Wardrobe(session: .platform { requestID, _ in
        try await createMirrorSession(requestID: requestID)
    })
}
```

3. Run on a camera-equipped device, grant camera access, choose a look and tap Start. Once the generated video appears, choose a second look. Stop when finished. Simulator has no physical camera.
4. Check the session against Platform usage. The SDK reports the host bundle identifier once per session for recording attribution, with ios-sdk as fallback. This label is self-reported and must never grant access.

## Embed in your own app

For a local installation, add `Binary` as a local Swift package and link `MirrorSDK`. Set NSCameraUsageDescription. Use MirrorClient(sessionProvider:referenceImage:) with the backend callback above and an async image callback mapping each garment UUID to catalogue JPEG bytes (up to 3,000,000 bytes). Follow the sample for the native video view and lifecycle. Switch garments on the same client. Stop on background or dismissal and retain the client until shutdown completes. If ending needs reconciliation, call stop again. Check lastReceipt after end and reconcile provisional values against Platform usage.

Before rollout, test camera input, motion, garment changes, backgrounding and reconnection on your target devices.

## Optional buyer signals

Use a separate client for each shopper. Collection starts off. After your app obtains the shopper’s permission for product analytics, call the consent method before Start to include the start event. Keep it off when permission is absent. Use catalogue UUIDs only, never customer, order or payment identifiers.

```swift
client.setSignalsConsent(granted: shopperAllowsAnalytics)
// Call each line only when the corresponding action actually occurs.
client.record(.productViewed, catalogueItem: itemID)
client.record(.productSaved, catalogueItem: itemID)
client.record(.addedToCart, catalogueItem: itemID)
client.record(.checkoutStarted, catalogueItem: itemID)
```

Platform must enable signals for the integration. The SDK obtains a separate short-lived credential during session registration. Consented sessions automatically report try-on requests, first frames, garment requests and applications, and session completion or failure. The host app supplies the four shopping actions. A checkout start does not establish a purchase.

Events attach to the most recent Start on this client. They can include actions after Stop for up to 15 minutes from session creation. Events before Start or without a grant are dropped. Delivery is best effort, in memory only, independent of video, usage and billing. The SDK includes a random device UUID scoped to this client. It stays in memory and resets on withdrawal. Platform stores an account-specific digest. No images, prompts, bundle names, contact details, hardware IDs or advertising IDs are included in the signal body. The SDK obtains the app bundle ID automatically for deployment attribution. Platform treats app and platform labels as unverified.

On withdrawal call `client.setSignalsConsent(granted: false)` immediately. This cancels queued sends and requests deletion for recently used, unexpired session grants on this client. Network delivery is best effort. Start a fresh session after renewed consent. Discard the client when switching shoppers. Account reports aggregate 30 days of activity and omit groups with fewer than five distinct sessions.
