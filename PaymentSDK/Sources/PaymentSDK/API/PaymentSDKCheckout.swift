import SwiftUI

/// **`extension View`** adds a modifier every SwiftUI view can use ≈ a Kotlin extension on `Modifier`.
/// This is the iOS version of `rememberPaymentSDKCheckout` + `checkout.launch(request)`.
extension View {

    /// Shows the PaymentSDK checkout screen whenever `request` is set, and gives back a ``PaymentResult``.
    ///
    /// ```swift
    /// @State private var paymentRequest: PaymentRequest?
    ///
    /// Button("Pay") { paymentRequest = PaymentRequest(orderId: "order-42", amountInCents: 1250) }
    ///     .paymentSDKCheckout(request: $paymentRequest) { result in ... }
    /// ```
    ///
    /// `onResult` is called exactly once per request, after the screen has closed. The SDK sets `request`
    /// back to `nil` when checkout ends.
    ///
    /// - `request`: a **`Binding`** (a read/write link to the app's `@State`): set it to open checkout.
    /// - `onResult`: **`@escaping`** because it's stored and called later, after the screen closes.
    /// - Returns **`some View`**: "a view whose exact type is hidden" ≈ a `@Composable` returning UI.
    public func paymentSDKCheckout(
        request: Binding<PaymentRequest?>,
        onResult: @escaping (PaymentResult) -> Void
    ) -> some View {
        modifier(CheckoutSheetModifier(request: request, onResult: onResult))
    }
}
