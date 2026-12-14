import SwiftUI

// MARK: - Route: connects the view model to the UI ≈ Android's `CheckoutRoute` composable

/// Owns the view model and the screen-level behaviour (closing, announcements, privacy). Draws nothing itself.
///
/// `struct ...: View` ≈ a `@Composable` function. `body` ≈ the composable's content.
struct CheckoutRoute: View {

    /// **`@State`** keeps the view model alive for as long as this screen is on screen, even when SwiftUI
    /// re-creates the `CheckoutRoute` struct ≈ `val viewModel: CheckoutViewModel by viewModels { factory }`.
    @State private var viewModel: CheckoutViewModel

    /// **`@Environment(\.scenePhase)`** reads a value SwiftUI provides: is the app active, inactive (app switcher
    /// open) or in the background? ≈ observing the lifecycle (`onPause` / `onStop`).
    @Environment(\.scenePhase) private var scenePhase

    #if os(iOS)
    /// `true` while the screen is being recorded, mirrored (AirPlay) or captured. ≈ part of what `FLAG_SECURE` blocks.
    @Environment(\.isSceneCaptured) private var isSceneCaptured
    #else
    private let isSceneCaptured = false // the Mac build (only used by `swift test`) has no screen capture flag
    #endif

    private let onFinish: (PaymentResult) -> Void

    /// The app's ``PaymentSDKAppearance``, ready for SwiftUI. Added in 2.0.0.
    private let theme: CheckoutTheme
    /// The texts in the app's chosen ``PaymentSDKConfig/locale`` (or the phone's language). Added in 2.0.0.
    private let strings: CheckoutStrings

    /// A custom `init`: builds the view model once. `_viewModel` is the `@State` wrapper itself
    /// (the underscore name is how you set a property wrapper's starting value).
    init(container: PaymentSDKContainer, request: PaymentRequest, onFinish: @escaping (PaymentResult) -> Void) {
        _viewModel = State(initialValue: CheckoutViewModel(
            request: request,
            merchantName: container.config.merchantName,
            validateCard: container.validateCard,
            payWithCard: container.payWithCard,
            loadPaymentIntent: container.loadPaymentIntent,
            payPaymentIntent: container.payPaymentIntent,
            log: container.log,
            versionBadge: container.versionBadge
        ))
        self.onFinish = onFinish
        self.theme = CheckoutTheme(container.config.appearance)
        self.strings = CheckoutStrings(locale: container.config.locale)
    }

    var body: some View {
        let state = viewModel.uiState
        CheckoutScreen(
            state: state,
            onCardNumberChange: viewModel.onCardNumberChange, // passing a method as a function ≈ `viewModel::onX`
            onExpiryMonthChange: viewModel.onExpiryMonthChange,
            onExpiryYearChange: viewModel.onExpiryYearChange,
            onCvvChange: viewModel.onCvvChange,
            onPayClick: viewModel.onPayClick,
            onCancel: { onFinish(.cancelled) }
        )
        // While charging, swiping the sheet down does nothing ≈ `BackHandler(enabled = isProcessing) {}`.
        // Leaving mid-charge would leave the customer unsure if they paid.
        .interactiveDismissDisabled(state.isProcessing)
        // **`.overlay { }`** draws on top ≈ a `Box` with a second child. Covers the card details when the app
        // leaves the foreground, so the app-switcher snapshot never shows them, and while the screen is recorded.
        // iOS has no `FLAG_SECURE`; this is the usual replacement.
        .overlay {
            if scenePhase != .active || isSceneCaptured {
                PrivacyCover()
            }
        }
        // 2.0.0: the app's look and language, applied ONCE here to everything above (screen + privacy cover).
        // ≈ Android wrapping `setContent { PaymentSDKTheme(appearance) { ... } }` in a context with another locale.
        // **`.environment(key, value)`** hands a value to every view inside ≈ `CompositionLocalProvider(...)`:
        // - `\.checkoutStrings`: our texts in the chosen language (see `CheckoutStrings`).
        // - `\.locale`: SwiftUI's own locale, so anything SwiftUI formats itself follows the same language.
        .checkoutTheme(theme)
        .environment(\.checkoutStrings, strings)
        .environment(\.locale, strings.locale)
        // **`.onChange(of:)`** ≈ `LaunchedEffect(key)`: runs when the value changes.
        .onChange(of: state.completedPayment) { _, receipt in
            guard let receipt else { return }
            onFinish(.success(.init(
                transactionId: receipt.transactionId,
                amountInCents: receipt.amountInCents,
                cardLast4: receipt.cardLast4,
                creditsEarned: receipt.creditsEarned,
                // For payment intents, the order id the server returned with the amount.
                orderId: viewModel.uiState.orderId
            )))
        }
        .onChange(of: state.paymentError) { _, error in
            guard let error else { return }
            // Makes VoiceOver say the error right away ≈ `liveRegion = LiveRegionMode.Polite`.
            AccessibilityNotification.Announcement(strings.paymentError(error)).post()
        }
    }
}

// MARK: - Screen: stateless, draws `state` and reports taps ≈ Android's `CheckoutScreen` composable

struct CheckoutScreen: View {
    let state: CheckoutUIState
    // **`@MainActor (String) -> Void`**: a callback that always runs on the main thread ≈ a UI lambda.
    // Marking it lets Swift 6 prove it's safe to hand to SwiftUI's `Binding`.
    let onCardNumberChange: @MainActor (String) -> Void
    let onExpiryMonthChange: @MainActor (String) -> Void
    let onExpiryYearChange: @MainActor (String) -> Void
    let onCvvChange: @MainActor (String) -> Void
    let onPayClick: @MainActor () -> Void
    let onCancel: @MainActor () -> Void

    /// The user's text size. At the largest **accessibility sizes**, month and year go one under the other.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Texts and amount format in the chosen language, set by `CheckoutRoute` ≈ reading a `CompositionLocal`.
    @Environment(\.checkoutStrings) private var strings

    var body: some View {
        // 0 until a payment intent has loaded: show nothing rather than a made-up amount.
        let amount = state.amountInCents > 0 ? strings.amount(state.amountInCents, currencyCode: state.currencyCode) : nil
        let inputsEnabled = !state.isProcessing
        // **`AnyLayout`** switches between a row and a column without rebuilding the fields ≈ choosing
        // `Row` or `Column` at runtime in Compose.
        let expiryLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 16))
        let expiryError = strings.fieldError(state.expiryError, invalidMessage: strings.expiryInvalid)

        // **`NavigationStack`** gives the screen a top bar ≈ `Scaffold(topBar = { TopAppBar(...) })`.
        NavigationStack {
            // **`ScrollView`** ≈ `Modifier.verticalScroll`: nothing gets cut off at large text sizes.
            ScrollView {
                // **`VStack`** ≈ `Column(verticalArrangement = Arrangement.spacedBy(16.dp))`.
                VStack(alignment: .leading, spacing: 16) {
                    Text(state.merchantName)
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader) // ≈ `semantics { heading() }`

                    VStack(alignment: .leading, spacing: 4) {
                        Text(strings.total).font(.subheadline).foregroundStyle(.secondary)
                        if state.isLoadingPayment {
                            ProgressView()
                        } else {
                            Text(amount ?? "—").font(.largeTitle.bold())
                        }
                    }
                    // Read "Total, $25.00" as one item instead of two ≈ `semantics(mergeDescendants = true)`.
                    .accessibilityElement(children: .combine)

                    PaymentTextField(
                        label: strings.cardNumber,
                        value: state.cardNumber,
                        onValueChange: onCardNumberChange,
                        errorMessage: strings.fieldError(
                            state.cardNumberError, invalidMessage: strings.cardNumberInvalid
                        ),
                        contentType: .cardNumber
                    )

                    expiryLayout {
                        PaymentTextField(
                            label: strings.expiryMonth,
                            value: state.expiryMonth,
                            onValueChange: onExpiryMonthChange,
                            errorMessage: expiryError,
                            contentType: .expiryMonth
                        )
                        PaymentTextField(
                            label: strings.expiryYear,
                            value: state.expiryYear,
                            onValueChange: onExpiryYearChange,
                            errorMessage: expiryError,
                            contentType: .expiryYear
                        )
                    }

                    PaymentTextField(
                        label: strings.cvv,
                        value: state.cvv,
                        onValueChange: onCvvChange,
                        errorMessage: strings.fieldError(state.cvvError, invalidMessage: strings.cvvInvalid),
                        contentType: .securityCode,
                        isSecret: true
                    )

                    // `if let` inside a view ≈ `state.paymentError?.let { Text(...) }` in Compose.
                    if let paymentError = state.paymentError {
                        Text(strings.paymentError(paymentError))
                            .foregroundStyle(.red)
                    }

                    Button(action: onPayClick) {
                        // **`HStack`** ≈ `Row`.
                        HStack(spacing: 12) {
                            if state.isProcessing {
                                ProgressView() // ≈ `CircularProgressIndicator`
                                Text(strings.processing)
                            } else {
                                Text(strings.payAmount(amount ?? "—"))
                            }
                        }
                        // **44pt** is Apple's minimum touch target ≈ Android's 48dp.
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent) // ≈ Material filled `Button`
                    .disabled(!inputsEnabled || amount == nil) // ≈ `enabled = inputsEnabled && amount != null`

                    // 2.1.0: which SDK version this is, for testers. Only in test setups (sandbox or `.debug` logging).
                    if let badge = state.versionBadge {
                        Text(badge)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .disabled(!inputsEnabled) // locks every field while charging
                .padding(16)
            }
            .toolbar {
                // **`.toolbar`** adds buttons to the top bar ≈ `TopAppBar(actions = { ... })`.
                ToolbarItem(placement: .cancellationAction) {
                    Button(strings.cancel, action: onCancel).disabled(!inputsEnabled)
                }
            }
        }
    }
}

// MARK: - One labelled field ≈ Android's private `PaymentTextField` composable

/// Which kind of card field this is, so iOS can offer the right keyboard and AutoFill.
enum CardFieldContentType {
    case cardNumber, expiryMonth, expiryYear, securityCode
}

/// `private` = only this file can use it ≈ Kotlin `private` at file level.
private struct PaymentTextField: View {
    let label: String
    let value: String
    let onValueChange: @MainActor (String) -> Void
    let errorMessage: String?
    let contentType: CardFieldContentType
    var isSecret = false

    /// From the app's ``PaymentSDKAppearance/cornerRadius``, handed down by `checkoutTheme`. `nil` = normal look.
    @Environment(\.checkoutCornerRadius) private var cornerRadius

    var body: some View {
        // **`Binding`**: a getter + setter pair the text field reads and writes ≈ `value` + `onValueChange`.
        let text = Binding(get: { value }, set: onValueChange)

        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline)
                .accessibilityHidden(true) // the field below already says its label

            Group { // **`Group`** applies the modifiers below to whichever field is shown
                if isSecret {
                    SecureField("", text: text) // ≈ `PasswordVisualTransformation()`: shows dots
                } else {
                    TextField("", text: text)
                }
            }
            .cardFieldBorder(cornerRadius) // ≈ `OutlinedTextField(shape = ...)`
            .frame(minHeight: 44)
            .cardFieldInput(contentType)
            // VoiceOver reads the label AND the actual problem ("Card number, This card has expired"),
            // not just "invalid input" ≈ `semantics { error(errorMessage) }`.
            .accessibilityLabel(errorMessage.map { "\(label), \($0)" } ?? label)

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .accessibilityHidden(true) // already part of the field's label above, so it isn't read twice
            }
        }
    }
}

extension View {
    /// The field's border. With no radius set, iOS's standard rounded field; with one, our own rounded outline,
    /// because the standard style has a fixed corner size.
    @ViewBuilder
    fileprivate func cardFieldBorder(_ cornerRadius: CGFloat?) -> some View {
        if let cornerRadius {
            self.padding(.horizontal, 10)
                .padding(.vertical, 8)
                // **`.overlay(shape.stroke())`** draws an outline on top ≈ `Modifier.border(1.dp, color, shape)`.
                .overlay(RoundedRectangle(cornerRadius: cornerRadius).stroke(.secondary.opacity(0.5)))
        } else {
            self.textFieldStyle(.roundedBorder)
        }
    }

    /// Number pad keyboard + AutoFill hints, iPhone only. **`#if os(iOS)`** ≈ a build-variant check:
    /// the code inside only compiles for iOS (the Mac build used by `swift test` skips it).
    @ViewBuilder // lets a function return different kinds of views from `if` branches ≈ a @Composable with `if`
    fileprivate func cardFieldInput(_ type: CardFieldContentType) -> some View {
        #if os(iOS)
        let contentType: UITextContentType = switch type {
        case .cardNumber: .creditCardNumber
        case .expiryMonth: .creditCardExpirationMonth
        case .expiryYear: .creditCardExpirationYear
        case .securityCode: .creditCardSecurityCode
        }
        self.keyboardType(.numberPad) // ≈ `KeyboardOptions(keyboardType = KeyboardType.NumberPassword)`
            .textContentType(contentType)
            .autocorrectionDisabled()
        #else
        self.autocorrectionDisabled()
        #endif
    }
}

/// What's shown instead of the card form while the app isn't active.
private struct PrivacyCover: View {
    @Environment(\.checkoutStrings) private var strings

    var body: some View {
        ZStack { // **`ZStack`** ≈ `Box`: children on top of each other
            Rectangle().fill(.background)
            VStack(spacing: 12) {
                Image(systemName: "lock.fill").font(.largeTitle) // **SF Symbols**: Apple's built-in icons ≈ Material Icons
                Text(strings.privacyCover).multilineTextAlignment(.center)
            }
            .padding(32)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Previews ≈ `@Preview`

/// **`#Preview`** ≈ `@Preview`: shows the screen in Xcode's canvas without running the app.
#Preview("Errors") {
    CheckoutScreen(
        state: CheckoutUIState(
            merchantName: "Movie Night Tickets",
            amountInCents: 2500,
            currencyCode: "USD",
            cardNumber: "4242424242424241",
            cardNumberError: .invalid,
            paymentError: .cardDeclined
        ),
        onCardNumberChange: { _ in }, onExpiryMonthChange: { _ in }, onExpiryYearChange: { _ in },
        onCvvChange: { _ in }, onPayClick: {}, onCancel: {}
    )
}

/// ≈ `@Preview(fontScale = 2f)`: checks the screen at a very large **Dynamic Type** size.
#Preview("Accessibility text size") {
    CheckoutScreen(
        state: CheckoutUIState(merchantName: "Movie Night Tickets", amountInCents: 2500, currencyCode: "USD", isProcessing: true),
        onCardNumberChange: { _ in }, onExpiryMonthChange: { _ in }, onExpiryYearChange: { _ in },
        onCvvChange: { _ in }, onPayClick: {}, onCancel: {}
    )
    .environment(\.dynamicTypeSize, .accessibility3)
}
