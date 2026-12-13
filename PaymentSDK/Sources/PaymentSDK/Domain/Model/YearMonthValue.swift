import Foundation

/// A year and month, e.g. June 2027. Same name as Android's `YearMonthValue`.
///
/// `Comparable` ≈ Kotlin's `Comparable<YearMonthValue>`: implementing `<` gives `<`, `>`, `<=`, `>=` and sorting.
struct YearMonthValue: Comparable, Sendable {
    let year: Int
    let month: Int

    /// `static func <` is how Swift defines an operator ≈ Kotlin's `operator fun compareTo`.
    static func < (lhs: YearMonthValue, rhs: YearMonthValue) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month) // tuples compare element by element, like compareValuesBy
    }

    /// Today's year and month. `Calendar` ≈ `java.util.Calendar`, but months start at 1, not 0.
    static func now(calendar: Calendar = .current) -> YearMonthValue {
        let parts = calendar.dateComponents([.year, .month], from: .now)
        // `!` force-unwraps an optional (≈ Kotlin `!!`). Safe here: we asked for exactly these components.
        return YearMonthValue(year: parts.year!, month: parts.month!)
    }
}
