import XCTest
@testable import Kanverta

final class NumberFormattingHelperTests: XCTestCase {

    // MARK: - formatAmount

    func testFormatAmountStandardCurrency() {
        let result = NumberFormattingHelper.formatAmount(1234.56, currencyCode: "USD")
        XCTAssertEqual(result, "1,234.56")
    }

    func testFormatAmountZeroDecimalCurrency() {
        let result = NumberFormattingHelper.formatAmount(1500.0, currencyCode: "JPY")
        XCTAssertEqual(result, "1,500")
    }

    func testFormatAmountZeroDecimalKRW() {
        let result = NumberFormattingHelper.formatAmount(50000.0, currencyCode: "KRW")
        XCTAssertEqual(result, "50,000")
    }

    func testFormatAmountZeroValue() {
        let result = NumberFormattingHelper.formatAmount(0.0, currencyCode: "USD")
        XCTAssertEqual(result, "0.00")
    }

    func testFormatAmountSmallDecimal() {
        let result = NumberFormattingHelper.formatAmount(0.01, currencyCode: "EUR")
        XCTAssertEqual(result, "0.01")
    }

    func testFormatAmountLargeNumber() {
        let result = NumberFormattingHelper.formatAmount(1000000.99, currencyCode: "GBP")
        XCTAssertEqual(result, "1,000,000.99")
    }

    func testFormatAmountRoundsToTwoDecimals() {
        let result = NumberFormattingHelper.formatAmount(1.999, currencyCode: "USD")
        XCTAssertEqual(result, "2.00")
    }

    // MARK: - formatRawAmount

    func testFormatRawAmountStandardCurrency() {
        let result = NumberFormattingHelper.formatRawAmount(1234.56, currencyCode: "USD")
        XCTAssertEqual(result, "1234.56")
    }

    func testFormatRawAmountZeroDecimalCurrency() {
        let result = NumberFormattingHelper.formatRawAmount(1500.0, currencyCode: "JPY")
        XCTAssertEqual(result, "1500")
    }

    func testFormatRawAmountNoGroupingSeparators() {
        let result = NumberFormattingHelper.formatRawAmount(1000000.0, currencyCode: "EUR")
        XCTAssertFalse(result.contains(","))
    }

    // MARK: - formatRate

    func testFormatRateHighValue() {
        // rate >= 1 uses rateFormatterHigh (2-4 decimals)
        let result = NumberFormattingHelper.formatRate(150.1234)
        XCTAssertTrue(result.contains("150"))
    }

    func testFormatRateMidValue() {
        // rate >= 0.01 and < 1 uses rateFormatterMid (4 decimals)
        let result = NumberFormattingHelper.formatRate(0.8765)
        XCTAssertTrue(result.contains("0.8765"))
    }

    func testFormatRateLowValue() {
        // rate < 0.01 uses rateFormatterLow (6 decimals)
        let result = NumberFormattingHelper.formatRate(0.001234)
        XCTAssertTrue(result.contains("0.001234"))
    }

    func testFormatRateExactlyOne() {
        let result = NumberFormattingHelper.formatRate(1.0)
        XCTAssertTrue(result.contains("1"))
    }

    func testFormatRateExactlyPointZeroOne() {
        // Boundary: 0.01 should use mid formatter
        let result = NumberFormattingHelper.formatRate(0.01)
        XCTAssertTrue(result.contains("0.01"))
    }

    // MARK: - formatDecimal

    func testFormatDecimalDefault() {
        let result = NumberFormattingHelper.formatDecimal(1234.5678)
        // Default maxDecimals is 2
        XCTAssertEqual(result, "1,234.57")
    }

    func testFormatDecimalCustomMaxDecimals() {
        let result = NumberFormattingHelper.formatDecimal(1.23456, maxDecimals: 4)
        XCTAssertEqual(result, "1.2346")
    }

    func testFormatDecimalZeroDecimals() {
        let result = NumberFormattingHelper.formatDecimal(1234.5678, maxDecimals: 0)
        XCTAssertEqual(result, "1,235")
    }

    func testFormatDecimalWholeNumber() {
        let result = NumberFormattingHelper.formatDecimal(1000.0)
        XCTAssertEqual(result, "1,000")
    }

    // MARK: - formatInputDisplay

    func testFormatInputDisplayEmpty() {
        XCTAssertEqual(NumberFormattingHelper.formatInputDisplay(""), "0")
    }

    func testFormatInputDisplaySimpleNumber() {
        XCTAssertEqual(NumberFormattingHelper.formatInputDisplay("5"), "5")
    }

    func testFormatInputDisplayThousands() {
        XCTAssertEqual(NumberFormattingHelper.formatInputDisplay("1000"), "1,000")
    }

    func testFormatInputDisplayMillions() {
        XCTAssertEqual(NumberFormattingHelper.formatInputDisplay("1000000"), "1,000,000")
    }

    func testFormatInputDisplayWithDecimal() {
        let result = NumberFormattingHelper.formatInputDisplay("12345.67")
        XCTAssertEqual(result, "12,345.67")
    }

    func testFormatInputDisplayDecimalPointOnly() {
        let result = NumberFormattingHelper.formatInputDisplay("100.")
        XCTAssertEqual(result, "100.")
    }

    func testFormatInputDisplayInvalidText() {
        XCTAssertEqual(NumberFormattingHelper.formatInputDisplay("abc"), "abc")
    }

    func testFormatInputDisplayDecimalWithTrailingZeros() {
        let result = NumberFormattingHelper.formatInputDisplay("123.40")
        XCTAssertEqual(result, "123.40")
    }

    // MARK: - parseNumber
    //
    // `parseNumber` was extracted from `CameraFullScreenView` (a `private
    // func` on the view, untestable where it sat) for the live DataScanner
    // OCR path (I3). It is a pure function of its parameter — moved as-is,
    // no logic changes.
    //
    // Cases below marked "ported" carry over the US/EU number-parsing
    // assertions from the deleted `OCRServiceTests` / `OCRServiceExtendedTests`
    // (git c408e4f^). Only the numeric-parsing assertion is kept — the
    // original tests also asserted `detectedUnit`/`category`, which came
    // from `OCRService.extractConvertibleValues`'s regex/currency-detection
    // pipeline, not from `parseNumber`. `parseNumber` does not do currency
    // or unit detection, so porting those assertions would recreate the
    // "tests for behaviour that does not exist" problem the OCR cleanup
    // fixed. Deliberately NOT ported: detectedUnit/category assertions,
    // `recognizedCurrencyCodes`, bounding-box math, and multi-value
    // extraction — all of those tested the deleted regex pipeline.

    // Ported from OCRServiceTests.testExtractUSFormattedNumber.
    func testParseNumberUSFormatWithThousandsAndDecimal() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("$1,234.56"), 1234.56)
    }

    // Ported from OCRServiceExtendedTests.testExtractUSFormattedLargeNumber.
    func testParseNumberUSFormatLargeNumber() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("$10,000.00"), 10000.0)
    }

    // Ported from OCRServiceExtendedTests.testExtractUSFormattedMillions.
    func testParseNumberUSFormatMultipleThousandsGroups() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("$1,234,567.89"), 1234567.89)
    }

    // Ported from OCRServiceTests.testExtractEuropeanFormattedNumber. The
    // original was a conditional assertion (`if let first, first.detectedUnit
    // == "EUR"`) because the old regex pipeline wasn't guaranteed to match
    // European format at all. Testing `parseNumber` directly removes that
    // ambiguity, so this becomes an unconditional assertion — a test
    // improvement, not a behaviour change.
    func testParseNumberEuropeanFormatWithThousandsAndDecimal() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("€1.234,56"), 1234.56)
    }

    // Ported from OCRServiceExtendedTests.testExtractPlainDecimalNumber.
    func testParseNumberPlainDecimal() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("3.14"), 3.14)
    }

    // Ported from OCRServiceExtendedTests.testExtractLargeInteger.
    func testParseNumberLargeInteger() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("999999"), 999999)
    }

    // Ported from OCRServiceExtendedTests.testExtractSingleDigit.
    func testParseNumberSingleDigit() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("7"), 7)
    }

    // Ported from OCRServiceTests.testExtractPlainNumber.
    func testParseNumberPlainInteger() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("42"), 42)
    }

    // New — not from the deleted suites. `parseNumber`'s comma-only branch
    // (no dot present) disambiguates a thousands separator from a decimal
    // comma by checking for exactly 2 groups with a 3-digit second group.
    // This exercises both sides of that branch, which no deleted test
    // covered directly.
    func testParseNumberCommaOnlyThousandsSeparator() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1,234"), 1234)
    }

    func testParseNumberCommaOnlyDecimalSeparator() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("12,5"), 12.5)
    }

    // New — nil-returning inputs.
    func testParseNumberEmptyStringReturnsNil() {
        XCTAssertNil(NumberFormattingHelper.parseNumber(""))
    }

    func testParseNumberNonNumericTextReturnsNil() {
        XCTAssertNil(NumberFormattingHelper.parseNumber("Hello World"))
    }

    // MARK: - parseNumber: repeated-separator grouping (fixed)
    //
    // A decimal point occurs at most once in a number, so a separator that
    // appears two or more times cannot be a decimal point — it
    // unambiguously means grouping. `parseNumber` now strips a
    // comma/dot that repeats 2+ times instead of falling through to the
    // single-separator ambiguity heuristic (which only handles exactly one
    // occurrence) or to `Double(_:)` (which rejects multiple dots outright).
    //
    // These two used to be characterization tests pinning a bug: on the
    // live DataScanner path, any plain (no-decimal) price of 1,000,000 or
    // more — e.g. a ¥1,234,567 price tag — silently failed to scan (no
    // haptic, no value inserted, no error shown) because `parseNumber`
    // returned nil for a tap Apple's scanner had already recognized.

    func testParseNumberThreeCommaGroupsWithoutDecimal() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1,234,567"), 1234567)
    }

    func testParseNumberMultiDotGroupingWithoutDecimal() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234.567"), 1234567)
    }

    func testParseNumberFourCommaGroupsWithoutDecimal() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("12,345,678"), 12345678)
    }

    // The motivating case: a yen price tag scanned by DataScanner, with the
    // currency symbol still attached (stripped by the leading cleanup step).
    func testParseNumberYenPriceWithRepeatedCommaGrouping() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("¥1,234,567"), 1234567)
    }

    // Indian numbering (lakh/crore grouping: last group of 3, then groups
    // of 2) also repeats the comma 2+ times, so the same rule resolves it
    // even though the group sizes differ from Western thousands grouping.
    func testParseNumberIndianLakhGrouping() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("12,34,567"), 1234567)
    }

    // MARK: - parseNumber: genuinely ambiguous single separator (unchanged)
    //
    // A lone comma or lone dot cannot be resolved from the string alone —
    // "1.234" is 1.234 in the US and 1234 in Germany, and the scanned tag's
    // locale is not knowable. These pin the existing heuristic (single
    // comma with 2 parts / 3-digit second part reads as grouping,
    // otherwise as a decimal) so a future change to that branch has to be
    // deliberate, not incidental.
    func testParseNumberAmbiguousSingleDotKeepsCurrentBehavior() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234"), 1.234)
    }

    func testParseNumberAmbiguousSingleCommaKeepsCurrentBehavior() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1,23"), 1.23)
    }

    // MARK: - parseNumber: 小数のない通貨

    // 円・ウォンなど小数のない通貨では、区切り1つ＋後ろちょうど3桁は
    // 桁区切りとしか読めない（¥1.234 は 1234円）。

    func testZeroDecimalCurrencyReadsSingleDotWithThreeDigitsAsGrouping() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234", currencyCode: "JPY"), 1234)
        XCTAssertEqual(NumberFormattingHelper.parseNumber("12.345", currencyCode: "KRW"), 12345)
        XCTAssertEqual(NumberFormattingHelper.parseNumber("¥1.234", currencyCode: "JPY"), 1234)
    }

    func testZeroDecimalCurrencyReadsSingleCommaWithThreeDigitsAsGrouping() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1,234", currencyCode: "JPY"), 1234)
    }

    /// 先頭の数字を読み落とした「¥.234」を、もっともらしい 234円にしてはいけない。
    func testZeroDecimalCurrencyDoesNotTreatLeadingSeparatorAsGrouping() {
        XCTAssertNotEqual(NumberFormattingHelper.parseNumber(".234", currencyCode: "JPY"), 234)
        XCTAssertNotEqual(NumberFormattingHelper.parseNumber("¥.234", currencyCode: "JPY"), 234)
    }

    /// 値札に付く記号・単位・空白は桁区切りの判断を邪魔しない。
    func testZeroDecimalCurrencyIgnoresSymbolsAndSpaces() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234円", currencyCode: "JPY"), 1234)
        XCTAssertEqual(NumberFormattingHelper.parseNumber("¥ 1.234", currencyCode: "JPY"), 1234)
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234 JPY", currencyCode: "JPY"), 1234)
    }

    /// 通貨を渡さない呼び出しは今までどおり。
    func testNilCurrencyKeepsAmbiguousDot() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234", currencyCode: nil), 1.234)
    }

    /// 後ろが3桁でなければ桁区切りとは言い切れないので、今の読み方のまま。
    func testZeroDecimalCurrencyKeepsNonGroupingSeparator() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.5", currencyCode: "JPY"), 1.5)
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1,23", currencyCode: "JPY"), 1.23)
    }

    func testZeroDecimalCurrencyLeavesMultiSeparatorParsingAlone() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234.567", currencyCode: "JPY"), 1234567)
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234,56", currencyCode: "JPY"), 1234.56)
    }

    /// 小数のある通貨は、通貨を渡しても読み方を変えない。
    func testDecimalCurrencyKeepsAmbiguousDot() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234", currencyCode: "USD"), 1.234)
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1.234", currencyCode: "EUR"), 1.234)
    }

    // MARK: - parseNumber: Unicode whitespace grouping (fixed)
    //
    // French and several other European locales group thousands with a
    // non-breaking space (U+00A0) or narrow no-break space (U+202F), not an
    // ASCII space (U+0020). The old cleaning step only stripped the ASCII
    // space, so those separators survived into the string handed to
    // `Double(_:)`, which rejected it — a French price tag like
    // "1 234 567 €" scanned via DataScanner silently failed (nil return,
    // `CameraFullScreenView.handleTappedText` treats nil as a no-op: no
    // haptic, no value inserted, no error shown). `parseNumber` now filters
    // every Unicode whitespace character (`Character.isWhitespace`, which
    // follows the Unicode White_Space property) instead of stripping only
    // U+0020.
    //
    // Escapes are used instead of pasting the literal separator characters
    // because several of them (U+00A0, U+202F, U+2009) are visually
    // indistinguishable from an ASCII space in source, and a future editor
    // or formatter could silently normalize a pasted one away.

    func testParseNumberNoBreakSpaceGrouping() {
        // U+00A0 NO-BREAK SPACE
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1\u{00A0}234\u{00A0}567"), 1234567)
    }

    func testParseNumberNarrowNoBreakSpaceGrouping() {
        // U+202F NARROW NO-BREAK SPACE
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1\u{202F}234\u{202F}567"), 1234567)
    }

    func testParseNumberThinSpaceGrouping() {
        // U+2009 THIN SPACE
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1\u{2009}234\u{2009}567"), 1234567)
    }

    // The motivating case: a French price tag scanned by DataScanner, with
    // the currency symbol still attached (stripped by the leading cleanup
    // step) and non-breaking-space grouping.
    func testParseNumberFrenchPriceWithNoBreakSpaceGrouping() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1\u{00A0}234\u{00A0}567 €"), 1234567)
    }

    func testParseNumberFigureSpaceGrouping() {
        // U+2007 FIGURE SPACE
        XCTAssertEqual(NumberFormattingHelper.parseNumber("1\u{2007}234\u{2007}567"), 1234567)
    }

    // MARK: - Newlines are not joined

    /// A multi-line transcript is not a single number. Joining its lines would
    /// turn an ambiguous blob into a confidently wrong value, so the parse must
    /// fail and leave the camera tap a no-op.
    func testParseNumberRejectsInteriorNewline() {
        XCTAssertNil(NumberFormattingHelper.parseNumber("1,234\n56"))
        XCTAssertNil(NumberFormattingHelper.parseNumber("1234\n5678"))
    }

    /// Leading and trailing newlines carry no such ambiguity.
    func testParseNumberToleratesSurroundingNewlines() {
        XCTAssertEqual(NumberFormattingHelper.parseNumber("\n1234\n"), 1234)
    }
}
