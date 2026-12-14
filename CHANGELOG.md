# Changelog

All notable changes to the PaymentSDK **iOS** SDK. Versions follow [Semantic Versioning](https://semver.org):
MAJOR = breaking change, MINOR = new feature (backwards compatible), PATCH = bug fix.

The iOS SDK starts at **1.4.0** on purpose: its public API matches the **Android SDK 1.4.0**, so both
platforms share one version number for the same features. There were no earlier iOS releases.

## 2.1.0

New optional settings only: apps on 2.0.0 compile and behave the same (MINOR version). Same as **Android 2.1.0**.

### Added
- **Logging** you control: `PaymentSDKConfig.logLevel` (`.none`, `.error` (default), `.info`, `.debug`) and
  `PaymentSDKConfig.logger` (a `@Sendable (PaymentSDKLogLevel, String) -> Void` closure; `nil` = Apple's unified log,
  subsystem `com.paymentsdk`, with `privacy: .private`). The SDK depends on no logging library.
  - Every line is **redacted** first: card numbers cut to the last 4 digits, `pk_`/`sk_` keys, `tok_` tokens and
    client secrets masked, error text included. Card input (number, CVV) is never logged.
  - In a Release build, `.debug` is lowered to `.info` automatically.
  - Logged: SDK set up, checkout opened, payment approved or not (with the error and order id), network/HTTP
    failures (status code only, never response bodies).
- **Version badge** for testers: "PaymentSDK 2.1.0 · Sandbox" under the Pay button, only with the sandbox or
  `.debug` logging. Real customers never see it.

## 2.0.0

The first iOS release published from its own repository, by **git tag** (`2.0.0`). Same features as the Android
SDK's next release.

**Why 2.0.0 and not 1.6.0:** the new `PaymentResult.processing` case is source-breaking (see Compatibility).
Semantic versioning says a breaking change needs a new MAJOR version, so apps upgrading know to check their code.

### How to add it
In Xcode: **File → Add Package Dependencies…**, paste `https://github.com/MounikVelagapudi/PaymentSDK-IOS`,
choose **Up to Next Major Version** from `2.0.0`. Or in a `Package.swift`:

```swift
.package(url: "https://github.com/MounikVelagapudi/PaymentSDK-IOS", from: "2.0.0")
```

### Migrating from 1.x
- Add `case .processing(let p)` to every `switch` over `PaymentResult`: show "Payment processing", don't offer to
  pay again, and ask your backend about `p.orderId`.

### Added
- `PaymentSDKConfig.appearance`: `PaymentSDKAppearance(colorMode:primaryColorRGB:cornerRadius:)` and
  `PaymentSDKColorMode` (`.system` / `.light` / `.dark`). Looks only, never money. **Applied in checkout:**
  light/dark, the Pay button's color, and the corners of the button and the text fields.
- `PaymentSDKConfig.locale`: checkout's language and amount format (`nil` = the phone's). **Applied:** amounts are
  formatted in that locale; texts come from that language when the SDK ships it (English only today, like Android).
- `PaymentResult.processing(Processing)` with `orderId`: the outcome isn't known yet (connection dropped after the
  card was sent, or the bank is still deciding). The app must not offer to pay again and should ask its backend.
  **Not returned by checkout yet** (TODO in `CheckoutViewModel`).
- `PaymentSDKConfig.allowedPaymentMethods`: `Set<PaymentMethodType>?` (`.card`, `.applePay`). A filter only: it can
  hide a method the server allows, never add one. An empty set stops the app. **Not applied yet.**

### Differences from Android (on purpose)
- `.applePay` instead of `GOOGLE_PAY`: each platform has its own wallet.
- `primaryColorRGB` is `0xRRGGBB` (Android's is ARGB `0xFF6200EE`); passing an ARGB number stops the app.
- `cornerRadius` is in points (Android: dp).

### Compatibility
- **Source-breaking:** apps with a `switch` over every `PaymentResult` case stop compiling ("switch must be
  exhaustive") until they add `case .processing`. Nothing changes at runtime. Hence **2.0.0**.
- The new `PaymentSDKConfig` parameters come last and all have defaults, so that part is not breaking.

## 1.5.0

Same features as Android 1.5.0.

### Added
- **Payment intents.** The merchant's backend creates an intent with its **secret key** (`sk_...`) and fixes the
  amount. The app passes only the **client secret** to `PaymentRequest.forPaymentIntent(clientSecret:)`.
  Checkout loads the amount from the server and pays the intent, so a tampered app can't change the price.
- `PaymentSDKConfig.publishableKey` (`pk_...`), sent as `Authorization: Bearer pk_...`. A secret key stops the app.
- **Headless API:** `PaymentSDK.retrievePaymentIntent(clientSecret:)` returns a `PaymentIntentLookup`
  (`.found` / `.failed(code)`) without opening checkout. It runs the same use case as the checkout screen.
- `PaymentSDKSandbox`: creates and checks intents offline, playing the merchant's backend in the sandbox.
  Intents expire after **15 minutes** and can be paid **once** (same rules as the shared server).

### Deprecated
- `PaymentRequest(orderId:amountInCents:currencyCode:)`: the app shouldn't decide the amount. Still works in 1.x.

### Compatibility
- **No breaking changes.** The new `PaymentSDKConfig` parameter has a default.

## 1.4.0

First iOS release. Same features, server contract and sandbox test cards as Android 1.4.0.

### Added
- **Public API:** `PaymentSDK.initialize(config:)`, `PaymentSDK.isInitialized`, `PaymentSDK.version`,
  `PaymentSDKConfig(merchantName:environment:)`, `PaymentSDKEnvironment.sandbox` / `.remote(baseURL:)`,
  `PaymentRequest(orderId:amountInCents:currencyCode:)`, `PaymentResult` (`.success`, `.cancelled`, `.failed`),
  `FailureReason`.
- **Checkout:** the `.paymentSDKCheckout(request:onResult:)` SwiftUI modifier. Card number, expiry month and year,
  CVV. Luhn check, expiry not in the past, 4-digit CVV for Amex and 3 otherwise. Tokenize, then charge.
- **Safe retries:** an `Idempotency-Key` header on every charge. Kept after a network error, timeout, 5xx, 408 or 429;
  replaced after a decline or when the card changes.
- **Reward credits:** `PaymentResult.Success.creditsEarned`, decided by the server (0 if missing, never negative).
- **Order id:** `PaymentResult.Success.orderId` echoes `PaymentRequest.orderId`.
- **Sandbox** (in-memory server) and **remote** (`URLSession`) environments. `http://` is allowed only for
  `localhost` / `127.0.0.1`; everything else must be `https://`.
- **Security:** card data is never stored or logged (masked `description`, `debugDescription` and `dump`);
  an ephemeral `URLSession` (no disk cache, no cookies); card details are hidden while the app is in the
  background or the screen is being recorded.
- **Accessibility:** VoiceOver reads each field's actual error, payment errors are announced, Dynamic Type up to
  accessibility sizes, 44pt touch targets, the merchant name is a header.

### Requirements
- iOS 17 or later. Swift 6 (Xcode 16 or later).

### Differences from Android 1.4.0
- `PaymentSDKEnvironment.remote(baseURL:)` takes a `URL` and doesn't accept `10.0.2.2` (Android emulator only).
- `FailureReason.invalidRequest` exists for parity but is never returned: an invalid `PaymentRequest` stops the
  app at creation time (`precondition`), like Android's `require`.
- `PaymentSDK.initialize` takes no `context`: iOS has none.
