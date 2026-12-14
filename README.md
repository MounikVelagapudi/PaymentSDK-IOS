# PaymentSDK-iOS

The **iOS version** of the Android payments SDK at `~/AndroidStudioProjects/PaymentSDK`.
Same idea, same structure, same server, written in **Swift** instead of Kotlin.

> **New to iOS?** Start with [section 8, iOS keywords for Android developers](#8-ios-keywords-for-android-developers).
> Every iOS term used in this project is explained there using the Android word you already know.

| | |
|---|---|
| **Location** | `~/XcodeProjects/PaymentSDK-iOS` |
| **Open with** | **Xcode** (Apple's IDE, the iOS version of Android Studio) |
| **App** | **`PaymentSDKExample`** (the iOS version of Android's `sample` app) |
| **SDK** | **`PaymentSDK`** **Swift Package** (created in step 1, the iOS version of Android's `:paymentsdk` module) |
| **Status** | **All 7 steps done.** SDK **1.5.0**: checkout, safe retries, reward credits, local server, used by **Entertainment-iOS**, **payment intents** + a headless lookup. **62 tests** pass (+3 end-to-end tests against the local server). |
| **Git** | Initialized, **nothing committed** yet |

---

## Contents

1. [Running it](#1-running-it)
2. [What's in the project](#2-whats-in-the-project)
3. [Inside the SDK](#3-inside-the-sdk)
4. [Safe retries and errors](#4-safe-retries-and-errors)
5. [Security and accessibility](#5-security-and-accessibility)
6. [Use PaymentSDK in another app (Entertainment-iOS)](#6-use-paymentsdk-in-another-app-entertainment-ios)
7. [Testing](#7-testing)
8. [iOS keywords for Android developers](#8-ios-keywords-for-android-developers)
9. [Plan](#9-plan)
10. [Progress log](#10-progress-log)

---

## 1. Running it

### Run the app

1. Open **`Example/PaymentSDKExample.xcodeproj`** in **Xcode** (double-click it, or **File → Open**).
2. At the top of the window, pick the **scheme** `PaymentSDKExample` and a **Simulator**, e.g. **iPhone 18 Pro**.
3. Press **▶ Run** or **⌘R** (Cmd + R).
4. The **iOS Simulator** opens and shows the app.

### Useful shortcuts

| Shortcut | What it does | Android Studio equivalent |
|---|---|---|
| **⌘R** | **Run** the app | ▶ Run (Shift+F10) |
| **⌘U** | Run all **tests** | Run tests |
| **⌘B** | **Build** only | Make Project |
| **⌘.** | **Stop** the app | ■ Stop |
| **⌘⇧K** | **Clean** build folder | Build → Clean Project |
| **⌥⌘↩** | Show/hide the **Preview** canvas | Compose Preview split view |

### Run the tests

```bash
swift test                         # from the repo root, on the Mac: 82 tests (≈ ./gradlew :paymentsdk:testDebugUnitTest)
xcodebuild test -scheme PaymentSDK -destination 'platform=iOS Simulator,name=iPhone 18 Pro'   # in the Simulator
```

Or in Xcode: open the repo folder (it has `Package.swift`) or the example project, pick the `PaymentSDK` scheme, press **⌘U**.

### Pay against the shared payment server

The server lives in the **Android project** and is **shared** by both apps:

```bash
cd ~/AndroidStudioProjects/PaymentSDK
./gradlew :server:run
```

1. Dashboard: **http://localhost:8080**.
2. In the app, turn on **"Use local server"** and pay with a test card. The payment shows up on the dashboard.
3. The **iOS Simulator** reaches the server at **`http://localhost:8080`**: it shares your Mac's network.
   (The Android emulator needs `10.0.2.2` instead.)

### Sandbox test cards (identical to Android)

Any future expiry (e.g. `12` / `30`), any 3-digit CVV (4 digits for Amex).

| Card | What happens |
|---|---|
| `4242 4242 4242 4242` | **Approved**, 25 credits for $25.00 |
| `4000 0000 0000 0002` | **Declined**: error on screen, try again |
| `4000 0000 0000 0119` | **First response lost**: "We couldn't reach the payment server", tap **Pay** again, it succeeds and you're charged **once** |

---

## 2. What's in the project

### The files

```
PaymentSDK-iOS/                              ← the repo root IS the SWIFT PACKAGE (≈ Android's :paymentsdk module)
├── Package.swift                            ← the package's build file (≈ paymentsdk/build.gradle.kts)
├── CHANGELOG.md                             ← what changed in each version
├── Sources/PaymentSDK/
│   ├── API/                                 PUBLIC: the only part other apps can see
│   ├── Presentation/Checkout/               SwiftUI screen + view model + theme + strings
│   ├── Domain/                              business rules, plain Swift (Model, Repository, UseCase)
│   ├── Data/                                URLSession client, fake server, DTOs, repository
│   ├── DI/PaymentSDKContainer.swift         creates the SDK's objects
│   └── Resources/Localizable.xcstrings      every text on screen (≈ res/values/strings.xml)
├── Tests/PaymentSDKTests/                   unit tests (≈ src/test/), same names as Android
├── Example/                                 ← the demo app (≈ Android's :sample)
│   ├── PaymentSDKExample.xcodeproj          ← the Xcode PROJECT (uses the package at `..`)
│   └── PaymentSDKExample/
│       ├── PaymentSDKExampleApp.swift       ← ENTRY POINT (@main); calls PaymentSDK.initialize
│       └── ContentView.swift                ← "2 movie tickets" screen, Pay button, switches
├── README.md, .gitignore
```

**Why `Package.swift` is at the root:** Swift Package Manager downloads a package **by git URL + tag** and reads
`Package.swift` from the **top of the repo**. In a subfolder, other apps couldn't add it by URL. The example app
lives in `Example/`, which SPM ignores (it only builds `Sources/` and `Tests/`).

Every Swift file has comments that say **what each type, function and attribute does, and its Android
equivalent** (e.g. `@Observable` ≈ `StateFlow`). Read the code side by side with the Android version.

### How the app uses the SDK (the whole integration)

```swift
import PaymentSDK

// Step 1: once, when the app starts
PaymentSDK.initialize(config: PaymentSDKConfig(
    merchantName: "Movie Night Tickets",                 // or environment: .remote(baseURL:)
    publishableKey: PaymentSDKSandbox.publishableKey     // 1.5.0: your pk_... key
))

// Step 2: wherever you take a payment. Your backend created the intent and sent back its client secret.
@State private var paymentRequest: PaymentRequest?

Button("Pay") { paymentRequest = .forPaymentIntent(clientSecret: clientSecretFromYourBackend) }
    .paymentSDKCheckout(request: $paymentRequest) { result in
        switch result {
        case .success(let payment): showReceipt(payment.transactionId, payment.creditsEarned)
        case .cancelled:            break
        case .failed(let failure):  log(failure.reason, failure.message)   // setup mistakes only
        }
    }
```

Setting `paymentRequest` opens checkout (like `checkout.launch(request)` on Android). When checkout closes, the SDK
sets it back to `nil` and calls `onResult` **exactly once**: swiping the sheet down counts as **`.cancelled`**.

### Payment intents (1.5.0): who decides the amount

Same design as Android (Android README §5):

```
App ──item ids──▶ Merchant backend ──secret key: create intent (amount)──▶ Payment server
App ◀──client secret──────────┘
App ── SDK(publishable key + client secret): retrieve amount, confirm with card token ──▶ Payment server
App ──"was sale X paid?"──▶ Merchant backend ──secret key: GET intent──▶ Payment server
```

| Piece | What it is |
|---|---|
| **Secret key** (`sk_`) | Creates intents, so it decides the price. **Only** the merchant's backend has it. |
| **Publishable key** (`pk_`) | Goes in `PaymentSDKConfig(publishableKey:)`, sent as `Authorization: Bearer pk_...`. A `sk_` key there stops the app. |
| **Client secret** | Permission to pay **one** intent. Expires after **15 minutes**; an intent is paid **once**. Never printed (masked `description`). |
| `PaymentRequest.forPaymentIntent(clientSecret:)` | Checkout loads the amount and order id from the server (spinner, then the amount) and pays the intent. |
| `await PaymentSDK.retrievePaymentIntent(clientSecret:)` | **Headless** lookup: `.found(orderId, amountInCents, currencyCode)` or `.failed(code)`. Same use case as checkout. |
| `PaymentSDKSandbox` | Plays the merchant backend offline: `createPaymentIntent(secretKey:...)`, `retrievePaymentIntent(secretKey:paymentIntentId:)`. Keys `pk_test_sandbox` / `sk_test_sandbox` (same as the local server). |
| `PaymentRequest(orderId:amountInCents:)` | **Deprecated**, still works in 1.x. |

The app should **ask its backend** whether a sale was paid, not trust the SDK's result alone.

### How the public API differs from Android, and why

| Android | iOS | Why |
|---|---|---|
| `class PaymentSDKConfig` + `@JvmOverloads` | **`struct`** with a `public init` and **default arguments** | Adding a field with a default later doesn't break apps that use it |
| sealed `PaymentSDKEnvironment` | **`struct`** with `static let sandbox` and `static func remote(baseURL:)` | Reads like an enum (`.sandbox`), but adding a third environment later won't break apps that `switch` over it |
| `Remote(baseUrl: String)` | `.remote(baseURL: URL)` | Swift uses **`URL`** for addresses. `10.0.2.2` isn't allowed: it's only for the Android emulator |
| sealed `PaymentResult` | **`enum`** with associated values: `.success(Success)`, `.cancelled`, `.failed(Failed)` | Host apps get an exhaustive `switch`, like `when` |
| `Success(transactionId, ...)` | `.success(Success)`, where `Success` is a **`struct`** | New fields can be added to `Success` without breaking anyone's `switch` |
| `require(...)` throws | **`precondition(...)`** stops the app | Both are programmer mistakes, found during development |
| `rememberPaymentSDKCheckout` | **`.paymentSDKCheckout(request:onResult:)`** modifier | The SwiftUI way to show another screen and get a result back |
| `FailureReason.INVALID_REQUEST` | `.invalidRequest`, kept but **never returned** | A Swift `PaymentRequest` is already checked when it's created |
| `@Deprecated` constructor | **`@available(*, deprecated)`** `init` | Same effect: still works, the compiler warns |
| sealed `PaymentIntentLookup` | **`enum`** `.found(Found)` / `.failed(Failed)` | Same shape as `PaymentResult` |
| `PaymentSDKSandbox.PUBLISHABLE_KEY` | `PaymentSDKSandbox.publishableKey` | Swift names constants in lowerCamelCase |

---

## 3. Inside the SDK

### Clean architecture: the same layers as Android

```
 API (public)        PaymentSDK, PaymentSDKConfig, PaymentRequest, PaymentResult, .paymentSDKCheckout
   │
 Presentation        CheckoutSheet → CheckoutRoute → CheckoutScreen        (SwiftUI)
   │                 CheckoutViewModel (@MainActor @Observable) owns the IDEMPOTENCY KEY
   ▼
 Domain              ValidateCardUseCase, PayWithCardUseCase                 (plain Swift)
   ▲                 protocol PaymentRepository  ← the domain only knows this
   │
 Data                PaymentRepositoryImpl → protocol PaymentAPI
                       ├─ FakePaymentAPI        (actor, .sandbox)
                       └─ URLSessionPaymentAPI  (.remote → the :server)
 DI                  PaymentSDKContainer picks the PaymentAPI. Nothing else knows which one.
```

**Presentation → Domain ← Data:** the domain doesn't import SwiftUI or URLSession. Switching from the fake
server to the real one (step 3) changed **only the data layer and one line in the container**.

### One payment, start to finish

1. The app sets `paymentRequest` → **`CheckoutSheet`** checks the SDK is initialized and opens the sheet.
2. The customer types; the **view model** keeps digits only, and any edit makes a **new idempotency key**.
3. **Pay** → **`ValidateCardUseCase`** (Luhn, expiry, CVV). Errors? Show them under the fields and stop.
4. **`PayWithCardUseCase`**: **tokenize** the card → **charge** the token with the idempotency key.
5. **Success** → `CheckoutRoute` builds `PaymentResult.success(...)` with `orderId`, the sheet closes,
   the app's `onResult` runs **once**. **Failure** → the error is shown and announced; the customer can retry.

### Where each Android file went

| Layer | Android (Kotlin) | iOS (Swift) | Notes |
|---|---|---|---|
| **api** | `PaymentSDK.kt`, `PaymentSDKConfig.kt`, `PaymentSDKEnvironment.kt`, `PaymentRequest.kt`, `PaymentResult.kt` | same names, `.swift` | |
| | `PaymentSDKCheckout.kt` (`rememberPaymentSDKCheckout`) | `PaymentSDKCheckout.swift` (`.paymentSDKCheckout` modifier) | |
| **presentation** | `CheckoutActivity.kt` | `CheckoutSheet.swift` | checks setup, shows the screen, returns the result |
| | `CheckoutScreen.kt` (`CheckoutRoute` + `CheckoutScreen`) | `CheckoutScreen.swift` (same two views) | |
| | `CheckoutViewModel.kt`, `CheckoutUiState.kt`, `AmountFormatter.kt` | `CheckoutViewModel.swift`, `CheckoutUIState.swift`, `AmountFormatter.swift` | |
| | `res/values/strings.xml` | `Resources/Localizable.xcstrings` + `CheckoutStrings.swift` | |
| | `CheckoutIntents.kt` | (not needed) | no Intents on iOS |
| **domain** | `model/*`, `PaymentRepository.kt`, `ValidateCardUseCase.kt`, `PayWithCardUseCase.kt` | same names | `Outcome<T>` → Swift's built-in **`Result<T, PaymentError>`** |
| **data** | `PaymentApi.kt` (Retrofit interface) | `PaymentAPI.swift` (protocol) | |
| | `PaymentApiFactory.kt`, `PaymentSDKHeadersInterceptor.kt` | `URLSessionPaymentAPI.swift` | URLSession setup + headers in one file |
| | `FakePaymentApi.kt` | `FakePaymentAPI.swift` (an **`actor`**) | |
| | `dto/PaymentDtos.kt`, `PaymentMappers.kt`, `PaymentRepositoryImpl.kt` | same names | |
| **di** | `PaymentSDKContainer.kt` | `PaymentSDKContainer.swift` | |

---

## 4. Safe retries and errors

Same rules as Android (Android README section 6). The view model owns the **idempotency key**:

| Situation | Same key or new key? | Why |
|---|---|---|
| Network error, timeout, dropped connection, **5xx, 408, 429** | **Same key** | We don't know if it was charged. Retrying with the same key is safe. |
| Card **declined**, or any other error | **New key** | A final answer. The next attempt is a new payment. |
| Customer **edits the card** | **New key** | Different card = different payment. |

How each server answer is turned into an error, all in **`PaymentRepositoryImpl.safeCall`**:

| What happens | Swift error the SDK sees | `PaymentError` | What the customer sees |
|---|---|---|---|
| `200 APPROVED` + `transactionId` | (none) | ✅ success | Sheet closes, the app gets the result |
| `200 DECLINED` | (none) | `.cardDeclined` | "Your card was declined. Try a different card." |
| No connection / timeout / dropped | **`URLError`** (≈ `IOException`) | `.networkUnavailable` | "We couldn't reach the payment server. Try again; you won't be charged twice." |
| `500`–`599`, `408`, `429` | `PaymentAPIError.httpStatus` (≈ `HttpException`) | `.networkUnavailable` | same as above |
| Other `4xx` (incl. `422` key reused), broken JSON, `APPROVED` without id | `httpStatus` / **`DecodingError`** | `.unknown` | "Something went wrong. Please try again." |

**Double taps** are ignored while a payment is running, and the fields are locked.

---

## 5. Security and accessibility

### Security

| Rule | Android | iOS |
|---|---|---|
| Never log card data | Overridden `toString()` | Masked **`description`**, **`debugDescription`** and **`customMirror`** (covers `print`, `po` and `dump`) on `CardInput`, `CardDetails`, `TokenizeRequestDTO` |
| Only the last 4 digits leave the SDK | `PaymentResult.Success.cardLast4` | same |
| Nothing written to disk | No `SavedStateHandle` | View model in memory only; **ephemeral `URLSession`** (no HTTP cache, no cookies) |
| No request logging | No `HttpLoggingInterceptor` | No logging in `URLSessionPaymentAPI` |
| HTTPS only | `require(https)` | `precondition(https)`, except `localhost` / `127.0.0.1` |
| Hide card details | **`FLAG_SECURE`** | A **privacy cover** over the form when **`scenePhase`** isn't `.active` (so the app-switcher snapshot is blank) and while **`isSceneCaptured`** (screen recording / mirroring) |
| Can't leave mid-charge | `BackHandler` | **`.interactiveDismissDisabled`** + Cancel disabled while processing |

### Accessibility

| Requirement | Android | iOS |
|---|---|---|
| Screen reader reads the actual field error | `semantics { error(msg) }` | The field's **`accessibilityLabel`** is "Card number, This card has expired" |
| Payment errors are announced | `liveRegion = Polite` | **`AccessibilityNotification.Announcement`** |
| Large text | `fontScale = 2f` preview | **Dynamic Type** up to accessibility sizes: `ScrollView`, expiry fields stack vertically, `#Preview` at `.accessibility3` |
| Big enough to tap | 48dp | **44pt** (`.frame(minHeight: 44)`) |
| Headings | `semantics { heading() }` | **`.accessibilityAddTraits(.isHeader)`** on the merchant name |
| **`.accessibilityElement(children: .combine)`** | Reads several views as one item ("Total, $25.00"). | **`semantics(mergeDescendants = true)`** |
| **`.accessibilityHidden(true)`** | VoiceOver skips this view. | `clearAndSetSemantics { }` / `invisibleToUser()` |

---

## 6. Use PaymentSDK in another app (Entertainment-iOS)

**Done:** the **Entertainment-iOS** app (`~/XcodeProjects/Entertainment-iOS`) now uses the SDK this way, like Android's
Entertainment POS uses the Android SDK. The app calls `PaymentSDK.initialize` in `EntertainmentApp.swift`, and the POS
package (`Packages/POS`) opens `.paymentSDKCheckout` from `PosScreen.swift`. See that repo's README, section 4.

### Requirements

- **iOS 17 or later.** The app's **deployment target** (≈ `minSdk`) must be 17+. Check this first: on Android,
  the Entertainment integration forced the SDK's `minSdk` down.
- **Xcode 16 or later** (the package uses Swift 6).

### Step 1: add the package

**From GitHub, by version (how partner apps do it, 2.0.0+):**
1. In Xcode: **File → Add Package Dependencies…**
2. Paste **`https://github.com/MounikVelagapudi/PaymentSDK-IOS`**, choose **Up to Next Major Version** from **`2.0.0`**.
3. Add the **`PaymentSDK`** library to the app **target**. Xcode records the exact version in **`Package.resolved`**
   (≈ a Gradle lock file).

The repo is private, so Xcode needs your GitHub account (**Xcode → Settings → Accounts**) to download it.

**As a local folder (while developing the SDK and the app together):**
1. **File → Add Package Dependencies… → Add Local…**
2. Pick the folder **`~/XcodeProjects/PaymentSDK-iOS`** (the folder with `Package.swift`).
3. Add the **`PaymentSDK`** library to the app **target**.

**By hand** in the new JSON project format (`project.xcproj`), with the path **relative to the `.xcodeproj`'s folder**:

```json
"packages": [ { "kind": "local", "path": "../PaymentSDK-iOS" } ],
...
"targets": [ { ...
  "package-product-members": [
    { "package": "PaymentSDK-iOS", "product-name": "PaymentSDK", "build-phase": { "build-phase": "frameworks" } }
  ],
} ]
```

Note: `"package"` is the **last folder name of the path** (`PaymentSDK-iOS`), not the name in `Package.swift`.
(That's why the example app, whose path is `..`, uses `"package": ".."`.)
Then check it: `xcprojformatter <App>.xcodeproj` (prints the file, or an error) and `xcodebuild ... build`.

**From another Swift package** (`Package.swift`):

```swift
dependencies: [.package(url: "https://github.com/MounikVelagapudi/PaymentSDK-IOS", from: "2.0.0")],
// or, while developing both together: .package(path: "../PaymentSDK-iOS")
targets: [.target(name: "MyFeature", dependencies: [.product(name: "PaymentSDK", package: "PaymentSDK")])]
```

### Step 2: initialize once

```swift
import PaymentSDK

@main struct EntertainmentApp: App {
    init() {
        PaymentSDK.initialize(config: PaymentSDKConfig(
            merchantName: "Movie Night Tickets",
            environment: .sandbox,  // or .remote(baseURL: URL(string: "https://payments.example.com/")!)
            publishableKey: PaymentSDKSandbox.publishableKey  // your pk_... key; never the sk_ one
        ))
    }
    var body: some Scene { WindowGroup { RootView() } }
}
```

### Step 3: take a payment

```swift
@State private var paymentRequest: PaymentRequest?

Button("Pay \(total)") {
    Task {
        // Your backend prices the order with its secret key and returns the intent's client secret.
        let clientSecret = try await backend.createPaymentSession(order)
        paymentRequest = .forPaymentIntent(clientSecret: clientSecret)
    }
}
.paymentSDKCheckout(request: $paymentRequest) { result in
    switch result {
    case .success(let payment):
        // Match by payment.orderId, show payment.transactionId and payment.creditsEarned.
        // The credit BALANCE always comes from your backend. Never add numbers up on the phone.
        // Then ask YOUR backend whether the order was really paid before marking it paid.
        confirmWithBackend(orderId: payment.orderId)
    case .cancelled:
        break                                   // the customer closed checkout
    case .failed(let failure):
        assertionFailure(failure.message)       // setup mistakes only (e.g. not initialized)
    }
}
```

**The app never sees card numbers, declines or network errors.** Checkout handles those and lets the customer
retry. The app only gets the **final result**.

### Good to know

| Topic | What to do |
|---|---|
| **UIKit app** (no SwiftUI) | Put the screen that has the Pay button in a **`UIHostingController`** (≈ `ComposeView` in a View-based screen). |
| **Local server** from the Simulator | `.remote(baseURL: URL(string: "http://localhost:8080/")!)`. `localhost` needs **no** App Transport Security exception (we checked). |
| **Real iPhone** → server on your Mac | Use the Mac's IP address over `http://`: needs **`NSAllowsLocalNetworking`** in the app's `Info.plist`, and the SDK only allows `http://` for `localhost`, so use HTTPS or test in the Simulator. |
| **Versions** | The local package always uses the code on disk. Its version is `PaymentSDK.version` and `CHANGELOG.md`. |
| **Remote (git) dependency** | SPM needs `Package.swift` at the **root** of a git repo, with a **git tag** like `2.0.0`. Done in Step 8.5: add it by URL from `2.0.0`. |

---

## 7. Testing

**62 tests** (Swift Testing), all passing, plus **3 end-to-end tests** that run against the real local server when you ask.
Same test names and cases as Android.

| File | What it checks | Android twin |
|---|---|---|
| `API/PaymentSDKConfigTests` | Sandbox default, HTTPS rule, `localhost` only, blank names stop the app (**exit tests**, Mac only) | `PaymentSDKConfigTest` |
| `Domain/ValidateCardUseCaseTests` | Luhn, required fields, month range, expired / this month, Amex CVV, **masked printing** | `ValidateCardUseCaseTest` |
| `Data/PaymentRepositorySandboxTests` | Approved (last 4, 25 credits), declined, **lost response + retry = one charge** | `PaymentRepositorySandboxTest` |
| `Data/PaymentAPITests` | What we **send**: method, path, JSON, `Idempotency-Key`, version headers, trailing slash, unknown fields ignored | `PaymentApiTest` |
| `Data/PaymentRepositoryRemoteTests` | How we **react**: 200, decline, credits missing/negative, 500/502/503/408/429, 400/401/404/422, broken JSON, timeout, dropped connection, offline | `PaymentRepositoryRemoteTest` |
| `Presentation/CheckoutViewModelTests` | Field errors, digits only, success, decline (+ new key), **safe retry (same key)**, **double tap**, locked inputs | `CheckoutViewModelTest` |
| `API/PaymentRequestTests` | Client secret never printed, `sk_` key stops the app, headless lookup before `initialize` = `"not_initialized"`, sandbox refuses a non-secret key (last 3 are **exit tests**) | `PaymentRequestTest` |
| `Presentation/CheckoutViewModelPaymentIntentTests` | Shows the **server's** amount and order id then pays; **expired** intent can't be paid; **already paid** intent isn't charged again | `CheckoutViewModelPaymentIntentTest` |
| `Presentation/AmountFormatterTests`, `CheckoutStringsTests` | `$12.50`, `¥500`, no rounding; strings come from the catalog | |
| `EndToEnd/LocalServerTests` | Against **`./gradlew :server:run`**: approved + credits, declined, lost response → **one** payment in the server's ledger | (Android tested this by hand on the emulator) |

**The fake network:** `TestUtil/StubServer.swift` is our **MockWebServer**. A **`URLProtocol`** answers every request
the SDK's `URLSession` makes, so no real network is used and tests run in parallel.

```bash
cd ~/XcodeProjects/PaymentSDK-iOS
swift test                                                      # 82 tests on the Mac
PAYMENTSDK_LOCAL_SERVER=1 swift test --filter LocalServerTests  # end to end (start the server first)
TEST_RUNNER_PAYMENTSDK_LOCAL_SERVER=1 xcodebuild test -scheme PaymentSDK \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -only-testing:PaymentSDKTests/LocalServerTests
```

In the Simulator, `xcodebuild test` runs 56 (the 6 exit tests need the Mac). `TEST_RUNNER_` passes the variable
into the Simulator.

---

## 8. iOS keywords for Android developers

### Tools

| iOS keyword | What it is, in simple English | Android equivalent |
|---|---|---|
| **Xcode** | Apple's IDE. Only runs on a Mac. | **Android Studio** |
| **Simulator** | A fake iPhone on your Mac. It **simulates** iOS; it doesn't emulate the hardware, so it's fast. | **Emulator** (AVD) |
| **Swift** | The programming language. Very similar to Kotlin. | **Kotlin** |
| **SwiftUI** | Apple's modern UI toolkit: describe the screen in code. | **Jetpack Compose** |
| **UIKit** | The older UI toolkit (view controllers, storyboards). | **Views + XML layouts** |
| **Swift Package Manager (SPM)** | Apple's built-in tool for libraries and modules. | **Gradle** dependencies + modules |
| **Swift Package** | A reusable library with its own folder and `Package.swift`. Our SDK will be one. | An **Android library module** / an AAR |
| **`Package.swift`** | The package's build file (name, platforms, targets, tests). Written in Swift. | **`build.gradle.kts`** |
| **CocoaPods / Carthage** | Older third-party dependency tools. **We don't use them.** | (old) manual jars |
| **Product** (in `Package.swift`) | What a package offers to other projects, e.g. the `PaymentSDK` **library**. | The **artifact** a module publishes (the AAR) |
| **`swift-tools-version`** | First line of `Package.swift`: the minimum SPM version needed to read it. | The **Gradle / AGP version** |
| **Local package dependency** | An app using a package from a **folder on disk**, not from a git URL. | `implementation(project(":paymentsdk"))` |
| **`project.xcproj`** | Xcode's newer **JSON** project file format (older projects use `project.pbxproj`). | `settings.gradle.kts` + `build.gradle.kts` |
| **`xcprojformatter`** | Xcode's command-line tool that checks and pretty-prints a `project.xcproj`. | `./gradlew help` failing on a broken build file |
| **String catalog** (`.xcstrings`) | One JSON file with every text and its translations. | **`res/values*/strings.xml`** |
| **`Bundle.module`** | The package's own resources (strings, images). | A library's **`R`** class |
| **`defaultLocalization`** / **`resources: [.process(...)]`** | In `Package.swift`: the strings' base language / which folder to bundle. | The default `values/` folder / `res/` |

### Project structure

| iOS keyword | What it is | Android equivalent |
|---|---|---|
| **Project** (`.xcodeproj`) | Holds targets, settings and file references. | The **Gradle project** |
| **Target** | One thing that gets built: an app, a framework or a test bundle. | A **Gradle module** (`:app`, `:sample`) |
| **Scheme** | "What to build and run, and how." Picked at the top of Xcode. | A **run configuration** |
| **Bundle identifier** | The app's unique ID, e.g. `com.paymentsdk.example`. | **`applicationId`** |
| **Info.plist** | The app's settings and permissions file (here **generated automatically**). | **`AndroidManifest.xml`** |
| **Deployment target** | The oldest iOS version the code supports. Our SDK: **iOS 17**. | **`minSdk`** |
| **Asset catalog** (`.xcassets`) | Images, colors and the app icon. | **`res/`** folders |
| **DerivedData** | Xcode's build output and caches. Safe to delete. | **`build/`** folders + Gradle cache |
| **Code signing / provisioning** | Apple's proof of who built an app. **Not needed for the Simulator.** | **Signing config / keystore** |
| **`NSAllowsLocalNetworking`** | `Info.plist` key that allows `http://` to local-network addresses. Not needed for `localhost`. | `network_security_config.xml` cleartext exception |
| **`#if os(iOS)`** | Code that only compiles for iOS (skipped in the Mac build that `swift test` uses). | A **build-variant** source set |
| **`// MARK: -`** | A heading in Xcode's file outline. | `// region` / `//endregion` |

### The Swift language

| Swift keyword | What it is | Kotlin equivalent |
|---|---|---|
| **`let` / `var`** | Constant / variable | **`val` / `var`** |
| **`struct`** | A value type: **copied** when passed around. Swift uses these a lot. | A `data class` (but copied, not shared) |
| **`class`** | A reference type: **shared** when passed around. | **`class`** |
| **`enum` with associated values** | An enum whose cases carry data, e.g. `case success(PaymentReceipt)`. | **`sealed interface`** / sealed class |
| **`Hashable`** | The type can be compared with `==` and used in a `Set` or as a dictionary key. | **`equals()` + `hashCode()`** (a `data class` gets both) |
| **`CaseIterable`** | An enum gets `allCases`, a list of every case. | **`entries`** (or `values()`) |
| **`Set<T>`** | A collection with no duplicates and no order. `[.card]` creates one when the type is known. | **`Set<T>`** / `setOf(...)` |
| **Backticked name** (`` `default` ``) | Lets you use a Swift keyword as a name. Callers still write `.default`. | Kotlin backticks (`` `is` ``) |
| **`Locale`** | A language + region, e.g. `Locale(identifier: "fr_FR")`. Formats numbers, dates and money. | **`java.util.Locale`** |
| **`@unknown default`** | A `switch` branch for cases a library may add **later**. Required for Apple's enums, so Apple can add cases without breaking apps. | An **`else`** branch in `when` |
| **Library evolution** | A build setting that keeps a compiled framework working with newer versions (a stable binary interface). Off for source packages like ours. | **Binary compatibility** of an AAR |
| **`guard case .x(let v) = value else { ... }`** | Checks for one enum case and pulls out its value; otherwise leaves early. | `val v = (value as? X) ?: return` |
| **`Package.resolved`** | The exact version of every package an app uses, written by Xcode/SPM. Commit it in apps. | A Gradle **lock file** |
| **`.package(url:from: "2.0.0")`** | "Any version from 2.0.0 up to (not including) 3.0.0": takes fixes and features, never breaking changes. | `2.+` in Gradle |
| **`@Entry`** | Creates a custom **environment value** in one line; views read it with `@Environment(\.name)`. | **`compositionLocalOf`** + `CompositionLocalProvider` |
| **`.preferredColorScheme(.dark)`** | Forces light or dark for the current window or sheet. `nil` = follow the phone. | `MaterialTheme(darkTheme = ...)` / `AppCompatDelegate.setDefaultNightMode` |
| **`.tint(color)`** | The accent color of buttons, links, switches and the text cursor inside. | `colorScheme.primary` |
| **`.lproj` folder** | One folder per language inside a bundle (`en.lproj`, `fr.lproj`); Xcode builds them from the string catalog. | **`values-fr/`** resource folders |
| **Points** | iOS's screen unit, the same on every screen density. | **dp** |
| **Named arguments** (`publishableKey: ...`) | Every argument is written with its label when you call a function. The label is part of the function's name. | Kotlin **named arguments** (optional in Kotlin, the default in Swift) |
| **`protocol`** | A contract that types promise to follow. | **`interface`** |
| **`extension`** | Adds functions to an existing type. | **Extension functions** |
| **Optional (`String?`)** | A value that may be missing (`nil`). | **Nullable** (`String?`, `null`) |
| **`guard let`** | "Unwrap this optional, or leave the function early." | `val x = y ?: return` |
| **`public` / `internal` / `private`** | Who can see it. **`internal` is the default**: only inside the same module. | Same words. Kotlin defaults to `public`, which is why we used **explicit API mode** on Android |
| **`throws` / `try` / `catch`** | Functions that can fail, and handling the failure. | Exceptions, `try` / `catch` |
| **`Result<Success, Failure>`** | A success value **or** an error. | Our **`Outcome<T>`** |
| **`Codable`** | Turns types into JSON and back, built in. | **kotlinx.serialization** `@Serializable` |
| **`static`** | Belongs to the type, not to an instance: `PaymentSDK.initialize(...)`. | A **`companion object`** / `object` member |
| **Enum with no cases used as a namespace** | `public enum PaymentSDK { static ... }`: a type nobody can create, only a home for static members. | **`object PaymentSDK`** |
| **`precondition(...)`** | "This must be true, or stop the app." For programmer mistakes. | **`require(...)`** |
| **`Equatable` / `Hashable`** | Can be compared with `==` / can be used in a `Set` or as a dictionary key. | `equals()` / `hashCode()` (a `data class` gives both) |
| **`Identifiable`** | Has an `id`, so SwiftUI can tell items apart. | A **`key`** in `LazyColumn` items |
| **Default arguments** | `init(merchantName:, environment: = .sandbox)`. | Same as Kotlin. No `@JvmOverloads` needed |
| **`private(set) var`** | Anyone can read it; only the type itself can change it. | `private val _state` + public `val state` |
| **`fileprivate`** | Visible only inside this file. | Kotlin `private` at **file level** |
| **Computed property** (`var last4: String { ... }`) | A property with no stored value, worked out each time. | `val last4 get() = ...` |
| **`callAsFunction`** | Lets you call an object like a function: `validateCard(input)`. | **`operator fun invoke`** |
| **`any PaymentRepository`** | "Some value that implements this protocol." | Using an **interface type** for a property |
| **Closures** (`{ x in ... }`, `$0`) | Lambdas. `$0` is the first argument. | **Lambdas**, `it` |
| **`@escaping`** | Marks a closure that's stored and called later, not just during the call. | (no marker in Kotlin) |
| **`inout` / `&`** | Passes a value the function can change in place. | Passing a mutable object / `update { }` |
| **`if case` / `guard case`** | Checks (and unpacks) one enum case. | `if (x is Sealed.Case)` with a smart cast |
| **`switch ... where`** | A `switch` case with an extra condition. | `when { cond -> }` |
| **`??`** | "Use this if nil." | **Elvis `?:`** |
| **`!`** (force unwrap) | "I'm sure it isn't nil; crash if it is." | **`!!`** |
| **`as?`** | A cast that gives `nil` if it fails. | **`as?`** |
| **`Self`** | The current type, e.g. `Self.declinedCard`. | Referring to the **companion object** |
| **Key path** (`\.isWhitespace`) | A reference to a property, usable as a function. | **Property reference** (`Char::isWhitespace`) |
| **`private init`** | An initializer only the type itself can call; others use a `static func` like `forPaymentIntent`. | **`private constructor`** + companion factory |
| **`@available(*, deprecated, message:)`** | Marks API as old: it still works, but the compiler warns callers. | **`@Deprecated(message)`** |
| **`defer { }`** | Runs when the function exits, whatever happens. | **`finally`** |
| **`Comparable`** + `static func <` | Defining `<` gives all comparisons and sorting. | **`Comparable`** + `operator fun compareTo` |
| **`Error`** | A protocol any type can adopt to be thrown. | Extending **`Exception`** |
| **`Encodable` / `Decodable`** | Write-only / read-only halves of `Codable`. | `@Serializable` (both ways) |
| **`CodingKeys`** / **`decodeIfPresent`** | The JSON key list / "decode this key if it's there, else `nil`". Used for `creditsEarned ?? 0`. | `@SerialName` / a property default (`= 0`) |
| **`JSONEncoder` / `JSONDecoder`** | Turn `Codable` values into JSON and back. Unknown keys are ignored by default. | `Json { ignoreUnknownKeys = true }` |
| **Raw string** (`#"{"a":1}"#`) | A string where `"` and `\` need no escaping. | Kotlin raw strings `"""..."""` |

### Concurrency (doing work in the background)

| Swift keyword | What it is | Kotlin equivalent |
|---|---|---|
| **`async` / `await`** | A function that can pause without blocking; call it with `await`. | **`suspend fun`** |
| **`Task { }`** | Starts async work. | **`launch { }`** / `viewModelScope.launch` |
| **`@MainActor`** | "This code always runs on the **main (UI) thread**." | `Dispatchers.Main` |
| **`actor`** | A class that's safe to use from many threads at once. | A class guarded by a **`Mutex`** |
| **`Sendable`** | Marks data as safe to pass between threads. | (no direct equivalent; immutable data) |
| **`OSAllocatedUnfairLock`** | A small, fast **lock**: one thread at a time reads or writes the value inside. | **`@Volatile`** / **`synchronized`** |
| **Swift 6 language mode** | The compiler **checks for data races** at compile time. Our package turns it on. | (no equivalent; like a very strict lint) |
| **`@Sendable` closure** | A closure that's safe to call from any thread. | A lambda with no shared mutable state |
| **`@MainActor` closure** (`@MainActor (String) -> Void`) | A callback that always runs on the main thread. | A UI lambda |
| **`@unchecked Sendable`** | "Trust me, this is thread-safe": for old classes the compiler can't check. | (no equivalent) |
| **`Task.sleep(for:)`** / **`Duration`** | Pauses without blocking a thread / a length of time (`.milliseconds(800)`). | **`delay()`** / `kotlin.time.Duration` |
| **`await task.value`** | Waits for a `Task` to finish (we use it in tests). | **`job.join()`** / `advanceUntilIdle()` |
| **`CancellationError`** | Thrown when a task is cancelled. | **`CancellationException`** |

### SwiftUI (building screens)

| SwiftUI keyword | What it is | Compose equivalent |
|---|---|---|
| **`View`** | A piece of UI. Every screen and component is a `View`. | A **`@Composable`** function |
| **`body`** | The property that describes what the view shows. | The composable's content |
| **`@main` / `App` / `WindowGroup`** | The app's entry point and its main window. | `Application` + `MainActivity` + `setContent` |
| **`@State`** | Local state owned by a view. | **`remember { mutableStateOf() }`** |
| **`@Binding`** | A two-way link to someone else's state. | Passing a **value + `onValueChange`** |
| **`@Observable`** | Makes a class's properties update the UI when they change. | **`StateFlow`** + `collectAsState()` |
| **`@ObservationIgnored`** | A property of an `@Observable` class that does **not** redraw the UI. | A plain `private var` next to your `StateFlow` |
| **`@Environment(\.x)`** | Reads a value SwiftUI provides (text size, app state...). | **`CompositionLocal`** (`LocalContext.current`) |
| **View model** | Same as Android: holds screen state and logic. | **`ViewModel`** |
| **`VStack` / `HStack` / `ZStack`** | Stack views vertically / horizontally / on top of each other. | **`Column` / `Row` / `Box`** |
| **`ScrollView`** | A scrollable area. | `Modifier.verticalScroll` |
| **`TextField` / `SecureField`** | Text input / hidden input (for the CVV). | **`TextField`** + `PasswordVisualTransformation` |
| **Modifiers** (`.padding()`, `.font()`) | Change how a view looks or behaves, chained with dots. | **`Modifier.padding()`** |
| **`.sheet` / `.fullScreenCover`** | Show a screen on top of the current one. | Starting an **Activity** / showing a dialog |
| **`.sheet(item:onDismiss:)`** | Shows a sheet while `item` isn't `nil`; `onDismiss` runs once it's fully closed. | `registerForActivityResult` + its callback |
| **`ViewModifier`** | A reusable bundle of modifiers, applied with `.modifier(...)`. Our checkout is one. | A **`Modifier`** extension / a wrapper composable |
| **`.onChange(of:initial:)`** | Runs code when a value changes (and once at the start if `initial: true`). | **`LaunchedEffect(key)`** |
| **`NavigationStack` / `.toolbar`** | A screen with a navigation bar; `.toolbar` adds buttons like "Cancel" to it. | `Scaffold` + `TopAppBar` actions |
| **`.borderedProminent`** | The filled button style. | Material **`Button`** (filled) |
| **`#Preview`** | Shows the view in Xcode's canvas without running the app. | **`@Preview`** |
| **`UIHostingController`** | Puts a SwiftUI view inside a UIKit screen. | **`ComposeView`** in a View-based screen |
| **`Toggle`** | An on/off switch with a label. | `Row` + `Text` + **`Switch`** |
| **`ProgressView`** | A spinner. | **`CircularProgressIndicator`** |
| **`.overlay { }`** | Draws something on top of a view. | A **`Box`** with a second child |
| **`Group`** | Applies modifiers to whichever child is shown; draws nothing itself. | (no layout node) |
| **`@ViewBuilder`** | Lets a function return different views from `if` branches. | A `@Composable` with `if` |
| **`AnyLayout`** (`HStackLayout` / `VStackLayout`) | Switch between a row and a column at runtime. | Choosing `Row` or `Column` |
| **`.disabled(true)`** | Disables a control and everything inside. | **`enabled = false`** |
| **`.interactiveDismissDisabled`** | Stops the user swiping a sheet down. | **`BackHandler`** that does nothing |
| **`.keyboardType(.numberPad)`** / **`.textContentType`** | Which keyboard to show / what AutoFill should offer. | **`KeyboardOptions`** / autofill hints |
| **SF Symbols** (`Image(systemName:)`) | Apple's built-in icon set. | **Material Icons** |

### Networking and storage

| iOS keyword | What it is | Android equivalent |
|---|---|---|
| **`URLSession`** | Apple's built-in networking. | **OkHttp** (+ Retrofit) |
| **`URLRequest`** | One HTTP request: URL, method, headers, body. | OkHttp **`Request`** |
| **`HTTPURLResponse`** | The response, including the **status code**. | OkHttp **`Response`** |
| **`URLError`** | A network failure (no connection, timeout). | **`IOException`** |
| **`URLProtocol`** (in tests) | Intercepts requests and returns fake answers. | **MockWebServer** |
| **`URLSessionConfiguration.ephemeral`** | A session that writes **nothing** to disk (no cache, no cookies). | An `OkHttpClient` without a `Cache` |
| **`timeoutIntervalForRequest`** | Give up if no data arrives for this long. | OkHttp **`readTimeout`** |
| **`session.data(for:)`** | Sends a request and `await`s the response. | A Retrofit **`suspend fun`** |
| **App Transport Security (ATS)** | iOS blocks plain `http://` by default. | **Network security config** (cleartext blocked) |
| **Keychain** | Secure storage for secrets and tokens. | **Android Keystore** |
| **LocalAuthentication** | Face ID / Touch ID prompts. | **BiometricPrompt** |
| **`UserDefaults`** | Simple key-value storage. **Never** for card data. | **SharedPreferences** / DataStore |

### Testing

| iOS keyword | What it is | Android equivalent |
|---|---|---|
| **Swift Testing** (`@Test`, `#expect`) | Apple's modern test framework. | **JUnit** (`@Test`, `assertEquals`) |
| **XCTest** | The older test framework, still common. | JUnit 4 |
| **XCUITest** | UI tests that tap through the app. | **Espresso** / Compose UI tests |
| **`swift test`** | Runs a package's tests from the terminal. | **`./gradlew test`** |
| **`@testable import`** | Lets tests see the package's `internal` code. | Tests in the **same module** see `internal` |
| **`.enabled(if:)` trait** | Skips a whole test suite unless a condition is true (e.g. an env var is set). | JUnit **`Assume`** / `@EnabledIfEnvironmentVariable` |
| **Exit test** (`#expect(processExitsWith:)`) | Checks that code **stops the program** (e.g. a failing `precondition`). Runs it in a separate process, so **Mac only**. | **`assertThrows`** |
| **`xcodebuild test`** | Runs tests from the terminal in a chosen **Simulator**. | `./gradlew connectedAndroidTest` |
| **`#expect(throws:)`** | Passes only if the code throws that error. | **`assertThrows`** |
| **`try #require(x)`** | Checks `x` isn't nil and unwraps it; stops the test if it is. | `assertNotNull` + `!!` |
| **`Issue.record("...")`** | Fails the test with a message. | **`fail("...")`** |
| **Parameterized test** (`@Test(arguments: [500, 429])`) | Runs one test once per value. | **`@ParameterizedTest`** |
| **Traits** (`.enabled(if:)`, `.serialized`) | Skip a suite unless a condition is true / run its tests one at a time. | **`Assume`** / no parallel execution |
| **`TEST_RUNNER_` prefix** | `xcodebuild` passes `TEST_RUNNER_X=1` into the Simulator as `X=1`. | `-Pandroid.testInstrumentationRunnerArguments` |

### Accessibility

| iOS keyword | What it is | Android equivalent |
|---|---|---|
| **VoiceOver** | Apple's screen reader. | **TalkBack** |
| **Dynamic Type** | The user's text-size setting; text must grow with it. | **Font scale** (`sp`) |
| **`.accessibilityLabel` / `.accessibilityHint`** | What VoiceOver reads for an element. | **`contentDescription`** / semantics |
| **`.accessibilityAddTraits(.isHeader)`** | Marks a heading. | **`semantics { heading() }`** |
| **`AccessibilityNotification.Announcement`** | Makes VoiceOver say something right now. | **Live region** |
| **44pt** | Apple's minimum touch target size. | **48dp** |

### Security

| iOS keyword | What it is | Android equivalent |
|---|---|---|
| **`scenePhase`** | Tells you when the app goes to the background, so card details can be hidden. | Lifecycle `onPause` / `onStop` |
| **`UIScreen.capturedDidChangeNotification`** | Tells you when the screen is being recorded. | (part of what **`FLAG_SECURE`** blocks) |
| **`CustomStringConvertible`** (`description`) | Controls how a value prints in logs. We **mask** card numbers there. | Overriding **`toString()`** |
| **`CustomReflectable`** (`customMirror`) | Controls what **`dump()`** shows. We hide the client secret there too. | (no equivalent; `toString()` covers it) |
| **`debugDescription`** / **`customMirror`** | What the debugger (`po`) and `dump()` show. We mask both too. | (no equivalent; Kotlin only has `toString()`) |
| **`isSceneCaptured`** | `true` while the screen is recorded or mirrored. We hide the card form then. | Part of what **`FLAG_SECURE`** blocks |
| **Privacy cover** | Hiding content when the app isn't active, so the **app-switcher snapshot** is blank. | `FLAG_SECURE` hiding the **Recents** preview |

---

## 9. Plan

Built in the **same order as Android** (see the Android README, "How we built it, step by step"). All steps done, through 9 (logging, **2.1.0** in code; **2.0.0** released) ✅

| Step | What | Key iOS words you'll meet |
|---|---|---|
| **0** | Project setup | **Xcode**, **target**, **scheme**, **bundle identifier** |
| **1** | Create the **`PaymentSDK` Swift Package**, the **public API**, and connect the app to it | **Swift Package**, **`Package.swift`**, **`public`**, **local package dependency** |
| **2** | **Checkout screen**, card validation, tokenize + charge, **fake server**, **safe retries** | **SwiftUI**, **`@Observable`**, **`async/await`**, **`actor`** |
| **3** | **Real networking** + tests with a fake network | **`URLSession`**, **`Codable`**, **`URLProtocol`**, **Swift Testing** |
| **4** | **Reward credits** | **`Codable`** defaults (`decodeIfPresent`) |
| **5** | Pay against the **shared local server** | **App Transport Security**, `localhost` |
| **6** | Make it usable by **another app** (version **1.4.0**, changelog); **Entertainment-iOS** uses it next | **Semantic versioning**, **local package dependency**, **git tag** |
| **7** | **Payment intents** + headless lookup (**1.5.0**) | **`@available(*, deprecated)`**, **`private init`**, **`CustomReflectable`** |
| **8.1** | Send the **publishable key** everywhere (the shared server got stricter) | **Named arguments**, **`.enabled(if:)`** |
| **8.2** | Config options: **appearance**, **locale**, **payment methods** (API only) | **`Hashable`**, **`CaseIterable`**, **`Locale`**, **`Set`**, backticked names |
| **8.3** | **`processing`** result (source-breaking: seen for real in Entertainment-iOS) | **`@unknown default`**, **library evolution**, `guard case` |
| **8.4** | Apply **theme** + **locale** in checkout | **`.preferredColorScheme`**, **`.tint`**, **`@Entry`**, **`.lproj`** |
| **8.5** | Own repo, package at the root, **2.0.0** by **git tag** | **`Package.resolved`**, **`from:`** version rule |
| **9** | **Logging** (level + host's logger + redaction) and a test-only **version badge** (**2.1.0**) | **`os.Logger`**, **`privacy: .private`**, **`#if DEBUG`**, **`Regex`**, `@Sendable` closures |

---

## 10. Progress log

### Step 0: Project setup ✅
- Moved the project from Xcode's temporary **"Untitled Projects"** folder to **`~/XcodeProjects/PaymentSDK-iOS`**.
- Renamed the app from `MyApp` to **`PaymentSDKExample`**: the folder, the **project**, the **target**, the **scheme** and the **`@main`** struct.
- Set the **bundle identifier** to **`com.paymentsdk.example`**.
- Confirmed it **builds** for the **iOS Simulator**.
- Added **`.gitignore`** and **`git init`**. Nothing committed.

### Step 1: The SDK boundary ✅

**What we did**
- Created the **`PaymentSDK` Swift Package** (`PaymentSDK/Package.swift`): minimum **iOS 17**, one **library product**,
  one test target, **Swift 6 language mode** (data races are compile errors). macOS 14 is listed only so
  **`swift test`** can run the tests on the Mac.
- Wrote the **public API**, matching Android **1.4.0**: `PaymentSDK`, `PaymentSDKConfig`, `PaymentSDKEnvironment`,
  `PaymentRequest`, `PaymentResult` (with `orderId` and `creditsEarned`), `FailureReason`, and the
  **`.paymentSDKCheckout(request:onResult:)`** modifier. Only these are **`public`**.
- **`CheckoutSheet`** (the iOS `CheckoutActivity`): if the SDK isn't initialized, it returns **`.failed(.notInitialized)`**
  straight away. Otherwise it shows checkout in a **sheet** and returns **exactly one** result. Closing the sheet by
  swiping it down returns **`.cancelled`**.
- A **placeholder checkout screen** (merchant name, amount, Cancel). The card form comes in step 2.
- **`AmountFormatter`**: `2500` + `USD` → `$25.00` with **`Decimal`**, and `500` + `JPY` → `¥500`. Never `Double`.
- Connected the app to the package as a **local package dependency**. The demo screen ("2 movie tickets", **Pay**
  button, last result, sandbox test cards) copies Android's `MainActivity`, using only the public API.
- **12 tests** (Swift Testing): the same cases as Android's `PaymentSDKConfigTest`, plus the amount formatter and the
  **`precondition`** checks (as **exit tests**).

**Why**
- **Boundary first**, like Android: once the public API is fixed, everything behind it can change freely.
- **`struct`s, not `enum`s, where the list may grow.** Adding a case to a public `enum` breaks every app that
  `switch`es over it, so only `PaymentResult` (which apps *should* handle exhaustively) is an `enum`.
- **A lock around the container**, so `initialize` is safe from any thread, like Android's **`@Volatile`**.

**How we added the local package**
The project uses Xcode's newer **`project.xcproj`** (JSON) format, so we added two entries by hand and checked
them with **`xcprojformatter`** and **`xcodebuild`**. In **Xcode's UI** this is **File → Add Package Dependencies… →
Add Local…** and pick the `PaymentSDK` folder.

```json
"packages": [ { "kind": "local", "path": "PaymentSDK" } ],
...
"package-product-members": [
  { "package": "PaymentSDK", "product-name": "PaymentSDK", "build-phase": { "build-phase": "frameworks" } }
],
```

The first says *"this folder is a package"*. The second **links** the `PaymentSDK` library into the app
(like `implementation(project(":paymentsdk"))`). Without it, the app **compiles** but fails to **link**.

**Check it**

| Command | Result |
|---|---|
| `cd PaymentSDK && swift test` | **12 tests** pass (Mac) |
| `xcodebuild test -scheme PaymentSDK -destination 'platform=iOS Simulator,name=iPhone 18 Pro'` | **9 tests** pass (the 3 exit tests are Mac-only) |
| `xcodebuild -project PaymentSDKExample.xcodeproj -scheme PaymentSDKExample ... build` | **BUILD SUCCEEDED**; the app launches in the Simulator |

### Step 2: The checkout flow ✅

**What we did**
- **Domain** (plain Swift, no SwiftUI or URLSession): `CardBrand`, `CardInput`, `CardDetails`, `CardValidation`,
  `CardToken`, `PaymentReceipt`, `PaymentError`, `YearMonthValue`, the **`PaymentRepository` protocol**,
  **`ValidateCardUseCase`** (Luhn, expiry not in the past, CVV 4 digits for Amex) and **`PayWithCardUseCase`**
  (tokenize, then charge). Android's `Outcome<T>` became Swift's built-in **`Result<T, PaymentError>`**.
- **Data:** the **`PaymentAPI` protocol**, the **DTOs** (`Codable`), **`FakePaymentAPI`** (an **`actor`**: the
  sandbox server with the same test cards as Android), and **`PaymentRepositoryImpl`** with one **`safeCall`**.
- **Presentation:** **`CheckoutViewModel`** (`@MainActor @Observable`) owns the **idempotency key**;
  **`CheckoutRoute`** + **`CheckoutScreen`** (same split as Android); every text in a **string catalog**.
- **Security:** masked printing everywhere; a **privacy cover** when the app leaves the foreground or the screen is
  recorded; no swipe-to-close while charging.
- **Accessibility:** errors in each field's VoiceOver label, announced payment errors, Dynamic Type (expiry fields
  stack at accessibility sizes), 44pt buttons, header trait.
- **Tests:** `ValidateCardUseCaseTests`, `PaymentRepositorySandboxTests`, `CheckoutViewModelTests`, `CheckoutStringsTests`.

**Why**
- **Tokenize first**, then use only the token: card data is held for the shortest time (less **PCI** scope).
- An **`actor`** for the fake server: Swift guarantees one caller at a time, so plain dictionaries are safe.
- **`CheckoutScreen` is stateless:** easy to preview at any state and text size.

**Check it:** 37 tests on the Mac, 34 in the Simulator. Screenshots taken at normal and accessibility text sizes.

### Step 3: Real networking ✅

**What we did**
- **`URLSessionPaymentAPI`**: `POST v1/tokens` and `POST v1/charges` with JSON, the `Idempotency-Key`, and the
  `User-Agent: PaymentSDK-iOS/1.4.0` + `X-PaymentSDK-Version` headers. An **ephemeral** session, 30 s timeout,
  **no logging**.
- **`PaymentAPIError.httpStatus`** for non-2xx answers, mapped in `safeCall`: 5xx / 408 / 429 → retryable,
  other 4xx → final. Exactly Android's rules.
- `PaymentSDKContainer` now picks **`FakePaymentAPI`** for `.sandbox` and **`URLSessionPaymentAPI`** for `.remote`.
- **`StubServer`** + **`StubURLProtocol`**: our MockWebServer. **`PaymentAPITests`** (what we send) and
  **`PaymentRepositoryRemoteTests`** (how we react to 200 / decline / 4xx / 5xx / broken JSON / timeout / dropped / offline).

**Why**
- Thanks to the layers, **only the data layer changed**. Screens and view models didn't.
- `URLProtocol` instead of a real local server: fast, no ports, and each test has its own fake host so they run in parallel.

**Check it:** 53 tests on the Mac, 50 in the Simulator.

### Step 4: Reward credits ✅

**What we did**
- `creditsEarned` added to `ChargeResponseDTO` → `PaymentReceipt` → `PaymentResult.Success`.
- **Missing** in the JSON → **0** (`decodeIfPresent ... ?? 0`). **Negative** → **0** (`max(credits, 0)`).
- The fake server awards **1 credit per whole dollar**, like Android's sandbox and the real server's `RewardsPolicy`.

**Why:** **the server decides, the app just shows it.** A phone can be modified, and reward rules change too often
to ship in app updates.

**Check it:** 55 tests on the Mac, 52 in the Simulator.

### Step 5: Pay against the shared local server ✅

**What we did**
- A **"Use local server"** switch in the example app: re-initializes the SDK with
  `.remote(baseURL: URL(string: "http://localhost:8080/")!)` (≈ Android's `10.0.2.2` switch).
- **`LocalServerTests`**: end-to-end tests against `./gradlew :server:run`, off unless `PAYMENTSDK_LOCAL_SERVER=1`.
- Checked **App Transport Security**: the example app reached `http://localhost:8080` with **no** `Info.plist`
  exception, because iOS exempts `localhost`. So nothing was added.

**Check it** (server running): all 3 end-to-end tests pass **on the Mac and in the Simulator**: approved
(25 credits from the server), declined, and **lost response → retry → exactly one payment** in the server's ledger.

### Step 6: Ready for another app (SDK 1.4.0) ✅

**What we did**
- **Version 1.4.0** (`PaymentSDK.version`, sent in every request header) and **`PaymentSDK/CHANGELOG.md`**.
  iOS starts at 1.4.0 so both platforms share one version number for the same API.
- [Section 6](#6-use-paymentsdk-in-another-app-entertainment-ios): how **Entertainment-iOS** adds the SDK as a
  **local Swift Package** (Xcode UI, the JSON project file, or `Package.swift`), initializes it and takes a payment.
- Every Swift file commented with **what each piece does and its Android equivalent**.

**Lessons from Android, applied up front**
- **Minimum OS:** Entertainment-iOS must target **iOS 17+**. Check before integrating, not during.
- **`orderId`** is in `PaymentResult.Success` from day one.

### Step 7: Payment intents + a headless API (SDK 1.5.0) ✅

**What we did** (same as Android Step 7)
- The **backend fixes the amount** (secret key); the app passes only a **client secret**
  (`PaymentRequest.forPaymentIntent(clientSecret:)`). Checkout shows a spinner, then the **server's** amount, and
  confirms the intent (`POST v1/payment_intents/retrieve` and `/confirm`, `Authorization: Bearer pk_...`).
- **`publishableKey`** in `PaymentSDKConfig`; a secret key there stops the app (**`precondition`**).
- **Headless** `PaymentSDK.retrievePaymentIntent(clientSecret:)` uses the **same use case** as checkout
  (`LoadPaymentIntentUseCase`). Headless never takes card numbers.
- **`PaymentSDKSandbox`** plays the merchant's backend offline. `SandboxIntentStore` is the shared in-memory list of
  intents (15-minute expiry, paid once); `FakePaymentAPI` answers **401** wrong key, **404** unknown, **409** already
  paid, **410** expired, and checks the idempotency key **before** "paid"/"expired" so a retry gets its first answer.
- New error `paymentUnavailable` ("This payment is no longer available...") for 404/409/410 on intent calls.
- The old `PaymentRequest(orderId:amountInCents:)` is **deprecated**, not removed. Version **1.5.0**, `CHANGELOG.md`.

**Why:** a tampered app could otherwise send any amount. Now the price lives only on the server.

### Step 8.1: Send the publishable key everywhere (server got stricter) ✅

**Why:** the shared server (Android repo, "Step 8") now **refuses card numbers from callers without a publishable
key**: `POST /v1/tokens` and `/v1/charges` answer **401** without `Authorization: Bearer pk_...`. Without the key,
anyone could use the server to check which stolen cards are real ("card testing").

**What we did**
- The SDK itself needed **no change**: `URLSessionPaymentAPI` already sends the key on **every** request when one is
  configured (≈ Android's `PaymentSDKHeadersInterceptor`).
- **`PaymentSDKExampleApp`** and **`ContentView`** now pass `publishableKey: PaymentSDKSandbox.publishableKey`
  in both sandbox and local-server mode. Before, the "Use local server" switch would have failed with 401.
- **`LocalServerTests`** create the API with the key, plus a new test: **without the key, the server refuses**, and
  the SDK reports `.unknown` (final, a setup mistake), **not** `.networkUnavailable` (which would mean "maybe
  charged, retry with the same key").

**Check it:** `swift test` → **66 passed**. With the server running,
`PAYMENTSDK_LOCAL_SERVER=1 swift test --filter LocalServerTests` → **4 passed**. The example app builds.

**What the iOS SDK gets for free from the shared server:** signed webhooks, the encrypted card vault, single-use
merchant-scoped tokens and keyed fingerprints all live on the **server**, so both SDKs benefit without any iOS
code. Only the **SDK-side contract** (config options, `processing` result) has to be ported (next steps).

### Step 8.2: New config options: appearance, locale, payment methods ✅

**What we did** (same as Android's "Unreleased" config; the **API only**, like Android: the logic is a TODO)
- New **`PaymentSDKAppearance`** (`colorMode`, `primaryColorRGB`, `cornerRadius`, `.default`) and
  **`PaymentSDKColorMode`** (`.system` / `.light` / `.dark`).
- New **`PaymentMethodType`** (`.card`, `.applePay`). The **server** decides which methods are allowed; the app can
  only **hide** some.
- **`PaymentSDKConfig`** gets `appearance`, `locale`, `allowedPaymentMethods`, all **last and with defaults**, so
  1.5.0 code still compiles (a test checks it). An empty `allowedPaymentMethods` stops the app (`nil` = no filter).
- **TODO(you)** comments where the logic goes: `CheckoutScreen.swift` (theme + locale, Step 8.4) and
  `CheckoutViewModel.swift` (payment methods filter, same 4 steps as Android).
- `CHANGELOG.md`: "Unreleased (1.6.0)".

**Where iOS differs from Android, on purpose** (good interview talking point: "same contract, native details")

| | Android | iOS | Why |
|---|---|---|---|
| Wallet | `GOOGLE_PAY` | `.applePay` | Each platform has its own wallet |
| Color | ARGB `0xFF6200EE` (`Long`) | RGB `0x6200EE` (`UInt32`) | A see-through Pay button is never wanted. An ARGB number by mistake stops the app |
| Size unit | dp | points | Each platform's own unit |
| Keeping old code compiling | plain class + **`@JvmOverloads`** | **default arguments** | Swift needs nothing extra |
| Enum case names | `SYSTEM`, `CARD` | `.system`, `.card` | Each language's naming style |

**Why a number, not a SwiftUI `Color`:** same contract as Android, and a number can be compared in tests;
two `Color`s that look identical may not be `==`.

**Check it:** `swift test` → **72 passed** (6 new: defaults, 1.5.0 code still compiles, values kept, empty methods
rejected, negative radius rejected, ARGB-by-mistake rejected). The example app builds.

**Note:** with both appearance checks in **one** test function, the second **exit test** wrongly reported success;
each in its own `@Test` works. Cause not pinned down, so these checks stay one per test.

### Step 8.3: A `processing` result ✅

**What we did** (same as Android's `PaymentResult.Processing`; the **API only**, the logic is a TODO)
- New case **`PaymentResult.processing(Processing)`** with `orderId`: "we don't know yet if the customer was charged".
  The app must **not** offer to pay again; it asks its **own backend**, which knows from the signed webhook.
- **TODO(you)** in `CheckoutViewModel.swift`: after a few network failures with the **same** idempotency key, finish
  with `.processing` instead of "try again" (same plan as Android).
- The **example app** shows "Payment processing for ...".
- **Entertainment-iOS** (`Packages/POS/.../PaymentSdkResults.swift`) maps it to an error that says not to charge
  again, plus a new test and a TODO to add a real "pending" state to the POS.

**We saw the break happen for real.** Entertainment-iOS uses the SDK as a **local path** package, so it always builds
against the newest SDK code. Before fixing it, building the POS package failed with:

```
PaymentSdkResults.swift:12:9: error: switch must be exhaustive
```

That's what every partner app would see: a **source-breaking** change, so strictly **2.0.0**.

| | Android | iOS |
|---|---|---|
| Type | `sealed interface` + `class Processing(orderId)` | `enum` + `case processing(Processing)` |
| What breaks | `when (result)` without `else` | `switch result` without `default` |
| How big libraries avoid it | Tell apps to keep an `else` branch | **`@unknown default`**, enforced only for libraries built with **library evolution** (like Apple's own frameworks) |

**Check it:** `swift test` → **73 passed**. Example app builds. POS package: **168 passed** (4 in the mapping suite).

**Heads-up (not caused by this step, as far as we can tell):** the POS test run crashed once with **signal 11**
(a crash, ≈ a native `SIGSEGV`) in tests that don't use PaymentSDK; the next two full runs passed. Worth a look.

### Step 8.4: Apply the theme and the locale in checkout ✅ (ahead of Android, where it's still a TODO)

**What we did**
- **`CheckoutTheme`** (new, internal) turns the app's plain numbers into SwiftUI values, and `.checkoutTheme(...)`
  applies them once around the checkout screen:

  | App sets | SwiftUI modifier | Compose equivalent |
  |---|---|---|
  | `colorMode` | **`.preferredColorScheme(.dark)`** (only for the checkout sheet, not the app) | `darkTheme = true` |
  | `primaryColorRGB` | **`.tint(Color(red:green:blue:))`** (Pay button, cursor) | `colorScheme.primary` |
  | `cornerRadius` | **`.buttonBorderShape(...)`** + our own rounded field outline | `shapes = Shapes(...)` |
  | `locale` | **`.environment(\.locale, ...)`** + our `checkoutStrings` | `createConfigurationContext(...)` |

- **Locale needed more than one line.** `String(localized:bundle:)` always uses the **phone's** language, and
  SwiftUI's `\.locale` doesn't change that. So `CheckoutStrings` is now a **value** holding the language's own
  folder inside the SDK (`en.lproj`; one per language) and the locale for amounts. Apple's own matching
  (**`Bundle.preferredLocalizations`**) picks the best language and falls back to English.
- The strings reach every view through a custom **environment value** (**`@Entry`**) ≈ a `CompositionLocal`.
- **Example app:** a **"Brand theme"** switch: dark, purple Pay button, rounder corners, French number format.

**What you'll see with French:** amounts like **"25,00 $US"**, but **English texts**, because only English ships
(same as Android). Adding French = translating the catalog, ideally the same day for both platforms (see the
"keeping Android and iOS in sync" story).

**Check it:** `swift test` → **82 passed** (9 new: theme mapping, color splitting, language folder, English
fallback, French amounts, phone default). The example app builds. Try it: turn on **Brand theme** and pay.

### Step 8.5: Its own repo + release 2.0.0 by git tag ✅

**What we did**
- First commit, authored by **Mounik Velagapudi**, pushed to **github.com/MounikVelagapudi/PaymentSDK-IOS**.
- **Moved `Package.swift`, `Sources/`, `Tests/` and `CHANGELOG.md` to the repo root**, and the example app into
  **`Example/`** (its project now points at the package with `..`). Swift Package Manager only finds a package whose
  `Package.swift` is at the top of the repo.
- **Version 2.0.0** everywhere (`PaymentSDK.version`, CHANGELOG with a **migration guide**). **2.0.0, not 1.6.0**,
  because `processing` breaks apps' exhaustive `switch`: semantic versioning requires a MAJOR bump.
- **Git tag `2.0.0`** on that commit. On iOS, **publishing = pushing the tag**: no artifact repository.

### Step 9: Logging (2.1.0, not released yet)

- **Public API:** `PaymentSDKConfig.logLevel` + `logger` (a `@Sendable (level, message)` closure ≈ Android's
  `fun interface PaymentSDKLogger`). The host plugs in its own logging; the default is **`os.Logger`**
  (subsystem `com.paymentsdk`) with **`privacy: .private`**, so text is hidden in logs collected from devices.
- **Inside:** every type logs through one `SdkLog` (`Logging/`), which drops lines below the level and runs
  everything through `Redactor` (card numbers → last 4; keys, tokens, client secrets masked; error text too).
- **Release safety:** **`#if DEBUG`** works inside a Swift package because SPM builds it with the app's
  configuration, so `.debug` becomes `.info` in Release (Android checks `FLAG_DEBUGGABLE` instead).
- **Version badge:** "PaymentSDK 2.1.0 · Sandbox" under the Pay button with the sandbox or `.debug` logging.
- **Check it:** `swift test` → **93 passed** (11 new, including a whole payment at `.debug` that fails if the card
  number, CVV or a token shows up in any line).
- **Release:** commit, then `git tag 2.1.0 && git push origin 2.1.0`.

**Android vs iOS release, side by side**

| | Android | iOS |
|---|---|---|
| What gets published | Built **AAR** + POM, uploaded | Nothing built: the **source code at a git tag** |
| Where | Maven repository (GitHub Packages) | The git repo itself |
| How a release happens | `./gradlew publish...` (CI, with a token) | `git tag 2.0.0 && git push origin 2.0.0` |
| How apps add it | `implementation("com.paymentsdk:paymentsdk:2.0.0")` | `.package(url: "...PaymentSDK-IOS", from: "2.0.0")` |
| Version pinning | Exact version in `build.gradle` | `from: "2.0.0"` = any 2.x.x; exact one in **`Package.resolved`** |
| Never change a release | Repos refuse to overwrite | Don't move or delete a tag once pushed (apps and caches remember it) |

**Tag names:** SPM reads **`2.0.0`** and **`v2.0.0`**; plain `2.0.0` is the usual style for Swift packages.

**Roadmap (not done)** with tag `1.4.0`, so apps can add it by URL (SPM needs `Package.swift` at a repo root)
- [ ] An **`async` API for UIKit apps** (`await PaymentSDK.presentCheckout(request)`), if Entertainment-iOS needs it
- [ ] **XCUITest** UI tests for checkout, including VoiceOver checks
- [ ] Refund API, saved cards (**Keychain** + **Face ID**), certificate pinning, Apple Pay, CI
