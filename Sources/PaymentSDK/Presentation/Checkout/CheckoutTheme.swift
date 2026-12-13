import SwiftUI

/// Turns the app's public ``PaymentSDKAppearance`` (plain numbers) into SwiftUI values for the checkout screen.
/// ≈ the `PaymentSDKTheme(appearance) { ... }` composable that wraps `MaterialTheme` on Android.
///
/// Why a separate type: the public API stays plain (no SwiftUI types, same as Android), and this small, `internal`
/// type is the ONE place that knows how to translate it. It's easy to test without drawing anything.
struct CheckoutTheme: Equatable {

    /// `nil` = follow the phone's light/dark setting. **`ColorScheme`** ≈ `isSystemInDarkTheme()`'s answer.
    let colorScheme: ColorScheme?

    /// The brand color, split into red/green/blue between 0 and 1 (what SwiftUI's `Color` needs). `nil` = default tint.
    let tint: RGB?

    /// Corner roundness in points. `nil` = the SDK's normal look.
    let cornerRadius: CGFloat?

    init(_ appearance: PaymentSDKAppearance) {
        // **`switch` as an expression** (Swift 5.9+) ≈ `val x = when (...) { ... }`.
        colorScheme = switch appearance.colorMode {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
        tint = appearance.primaryColorRGB.map(RGB.init(hex:)) // `.map` on an Optional ≈ Kotlin's `?.let { }`
        cornerRadius = appearance.cornerRadius.map { CGFloat($0) }
    }

    /// One color as three numbers from 0 to 1.
    struct RGB: Equatable {
        let red: Double
        let green: Double
        let blue: Double

        /// `0x6200EE` → red 0x62, green 0x00, blue 0xEE, each divided by 255.
        /// **`>>`** shifts the bits right and **`&`** keeps the last 8 bits ≈ Kotlin's `shr` and `and`.
        init(hex: UInt32) {
            red = Double((hex >> 16) & 0xFF) / 255
            green = Double((hex >> 8) & 0xFF) / 255
            blue = Double(hex & 0xFF) / 255
        }

        var color: Color { Color(red: red, green: green, blue: blue) }
    }
}

extension EnvironmentValues {
    /// Corner roundness for checkout's text fields, handed down to every field without passing it by hand.
    /// **`@Entry`** creates an **environment value** in one line ≈ `compositionLocalOf<Dp?> { null }`.
    @Entry var checkoutCornerRadius: CGFloat? = nil
}

extension View {
    /// Applies the theme to everything inside ≈ wrapping content in `MaterialTheme(colorScheme, shapes) { }`.
    /// Each line is one SwiftUI **modifier**:
    /// - **`.preferredColorScheme`**: light or dark for this presentation (the checkout sheet), not the whole app.
    ///   `nil` = follow the phone ≈ `darkTheme = isSystemInDarkTheme()`.
    /// - **`.tint`**: the accent color, used by the Pay button and the text cursor ≈ `colorScheme.primary`.
    /// - **`.buttonBorderShape`**: corner shape of bordered buttons ≈ `shapes = Shapes(...)` for buttons.
    /// - **`.environment(\.checkoutCornerRadius, ...)`**: hands the radius to the text fields below.
    func checkoutTheme(_ theme: CheckoutTheme) -> some View {
        self
            .preferredColorScheme(theme.colorScheme)
            .tint(theme.tint?.color)
            .buttonBorderShape(theme.cornerRadius.map { .roundedRectangle(radius: $0) } ?? .automatic)
            .environment(\.checkoutCornerRadius, theme.cornerRadius)
    }
}
