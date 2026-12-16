# iKawn Mirror for iOS

Evaluation kit for iPhone and iPad running iOS 16 or later. The SDK is proprietary. Use requires a written partner or enterprise agreement with iKawn. The example uses Standard at 720p. It draws from the existing iKawn Platform credit balance of the server key owner. Queueing, pricing and recording preferences follow the existing API.

## Start here

This preview includes the compiled Swift framework, an Xcode sample and [third-party notices](Binary/THIRD_PARTY.md). See the [partner licence](LICENSE) for usage and redistribution restrictions.

### Try the sample

```sh
git clone https://github.com/ikawn/mirror-ios-sdk.git
cd mirror-ios-sdk
open Example/MirrorWardrobe.xcodeproj
```

The sample starts in preview mode. Connect your backend as described below to run live sessions.

### Add MirrorSDK to an existing iOS app

In Xcode, choose **File > Add Package Dependencies**. Enter `https://github.com/ikawn/mirror-ios-sdk.git`, select exact version `0.1.0-evaluation.1` and link `MirrorSDK`. Use either the remote package or the local package in `Binary` in any one project.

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

For a local installation, add `Binary` as a local Swift package and link `MirrorSDK`. Set NSCameraUsageDescription. Use MirrorClient(sessionProvider:referenceImage:) with the backend callback above and an async image callback mapping each garment UUID to catalogue JPEG bytes (up to 3,000,000 bytes). Follow the sample for the native video view and lifecycle. Switch garments on the same client. Stop on background or dismissal and retain the client until shutdown completes. If ending needs reconciliation, call stop again. Check lastReceipt after end and reconcile provisional values against Platform usage. Shopping signals are disabled on this path.

The sample and framework are for evaluation. Verify the physical camera, movement, switching, backgrounding and reconnection on your target devices before rollout.
