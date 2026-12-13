/// How the SDK's checkout screen should look, so it matches the host app. Added in 2.0.0.
/// ≈ Android's `class PaymentSDKAppearance`.
///
/// Simple-English notes:
/// - This only changes LOOKS. It can never change what is charged or where the money goes,
///   so it's safe to let the app set it.
/// - The color is a plain number (`0x6200EE`), NOT a SwiftUI **`Color`**. Why: it's the same on Android (an ARGB
///   number), so both SDKs share one contract, and a number can be checked in tests and logged. A `Color` can't be
///   compared reliably (two `Color`s that look the same may not be `==`).
/// - A **`struct`** with defaults in its `init`: adding an option later doesn't break apps that don't use it.
///   (Android needs a plain class + `@JvmOverloads` for that; Swift gets it for free.)
/// - **`Hashable`** = can be compared with `==` and put in a `Set` ≈ `equals()` + `hashCode()`.
public struct PaymentSDKAppearance: Sendable, Hashable {

    /// Light, dark, or follow the phone's setting.
    public let colorMode: PaymentSDKColorMode

    /// Main brand color as `0xRRGGBB`, used for the Pay button. `nil` = the SDK's default color (the system tint).
    /// Android uses ARGB (`0xFF6200EE`); iOS leaves out the alpha because a see-through Pay button is never wanted.
    public let primaryColorRGB: UInt32?

    /// Corner roundness of buttons and text fields, in **points** (iOS's unit ≈ Android's dp). `nil` = the default.
    public let cornerRadius: Double?

    public init(colorMode: PaymentSDKColorMode = .system, primaryColorRGB: UInt32? = nil, cornerRadius: Double? = nil) {
        // Same rules as Android's `require(...)`: a mistake here is a programmer bug, found during development.
        precondition(primaryColorRGB == nil || primaryColorRGB! <= 0xFFFFFF, "primaryColorRGB must be 0xRRGGBB")
        precondition(cornerRadius == nil || cornerRadius! >= 0, "cornerRadius must be 0 or more")
        self.colorMode = colorMode
        self.primaryColorRGB = primaryColorRGB
        self.cornerRadius = cornerRadius
    }

    /// Everything default: the SDK's own look, following the phone's light/dark setting.
    /// ≈ Android's `PaymentSDKAppearance.DEFAULT`. `default` is a Swift keyword, so the name needs **backticks**
    /// here; apps still write it normally: `.default`.
    public static let `default` = PaymentSDKAppearance()
}

/// Which color scheme checkout uses. ≈ Android's `enum class PaymentSDKColorMode { SYSTEM, LIGHT, DARK }`.
/// Swift enum cases are lowerCamelCase by convention (`.system`), Kotlin's are UPPER_CASE.
public enum PaymentSDKColorMode: Sendable, Hashable, CaseIterable {
    case system
    case light
    case dark
}
