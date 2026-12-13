import SwiftUI
import Testing
@testable import PaymentSDK

/// The app's plain-number ``PaymentSDKAppearance`` becomes the right SwiftUI values.
/// Tested without drawing anything, like testing a Compose theme's `ColorScheme` values.
struct CheckoutThemeTests {

    @Test func defaultAppearanceChangesNothing() {
        let theme = CheckoutTheme(.default)
        #expect(theme.colorScheme == nil) // follow the phone
        #expect(theme.tint == nil)        // iOS's own accent color
        #expect(theme.cornerRadius == nil)
    }

    @Test func colorModeMapsToAColorScheme() {
        #expect(CheckoutTheme(PaymentSDKAppearance(colorMode: .light)).colorScheme == .light)
        #expect(CheckoutTheme(PaymentSDKAppearance(colorMode: .dark)).colorScheme == .dark)
    }

    @Test func brandColorIsSplitIntoRedGreenBlue() {
        let tint = CheckoutTheme(PaymentSDKAppearance(primaryColorRGB: 0x6200EE)).tint
        #expect(tint == CheckoutTheme.RGB(hex: 0x6200EE))
        #expect(tint?.red == Double(0x62) / 255)
        #expect(tint?.green == 0)
        #expect(tint?.blue == Double(0xEE) / 255)
    }

    @Test func whiteAndBlackAreTheEnds() {
        let white = CheckoutTheme.RGB(hex: 0xFFFFFF)
        #expect(white.red == 1 && white.green == 1 && white.blue == 1)
        let black = CheckoutTheme.RGB(hex: 0x000000)
        #expect(black.red == 0 && black.green == 0 && black.blue == 0)
    }

    @Test func cornerRadiusIsPassedThrough() {
        #expect(CheckoutTheme(PaymentSDKAppearance(cornerRadius: 12)).cornerRadius == 12)
    }
}
