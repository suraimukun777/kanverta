import Foundation

enum AppConstants {
    static let appName = "Kanverta"

    enum API {
        static let exchangeRateAPIBaseURL = "https://open.er-api.com/v6"
        static let frankfurterBaseURL = "https://api.frankfurter.app"
        static let coinGeckoBaseURL = "https://api.coingecko.com/api/v3"
        static let requestTimeoutSeconds: TimeInterval = 15
        static let historicalRequestTimeoutSeconds: TimeInterval = 20
    }

    enum StoreKit {
        static let removeAdsProductID = "com.kanverta.app.removeads"
    }

    enum Ads {
        #if DEBUG
        static let bannerAdUnitID = "ca-app-pub-3940256099942544/2934735716"
        #else
        static let bannerAdUnitID = "ca-app-pub-2763721533442169/3893154995"
        #endif
    }

    enum Limits {
        static let maxFavorites = 50
        static let maxHistoryItems = 1000
        static let defaultDecimalPlaces = 2
        static let cacheExpirationHours = 1
        static let historicalCacheCleanupDays = 2000
        static let historicalCacheCoverageThreshold = 0.7
        static let maxInputLength = 15
        static let maxCachedBases = 10
    }

    enum FormulaParser {
        static let maxInputLength = 500
        static let maxNestingDepth = 10
        static let maxTokenCount = 200
        static let maxNumberDigits = 18
    }

    enum Currency {
        static let zeroDecimalCurrencies = SharedConstants.zeroDecimalCurrencies
        /// Decimals kept for crypto/metals when a formula's value is written back.
        static let specialCodeFormulaDecimals = 8
    }

    enum Timing {
        static let conversionDebounceMilliseconds = 300
        static let backgroundRefreshIntervalSeconds: TimeInterval = 3600
        static let weeklyDownsampleDays = 7
        /// ★タップ後のトーストが出ている時間
        static let favoriteToastSeconds: TimeInterval = 2.0
    }

    enum Animation {
        static let swapDuration: Double = 0.4
        static let cardAppearDuration: Double = 0.3
        static let pulseInterval: Double = 2.0
    }

    enum URLs {
        static let frankfurterWebsite = "https://www.frankfurter.app"
        static let supportEmail = "kanverta.app@gmail.com"
    }

    enum Theme {
        static let defaultAccentColorHex = "#FF6B35"
    }

    enum Camera {
        static let processEveryNthFrame = 5
    }

    enum Layout {
        static let numberPadButtonHeight: CGFloat = 56
        /// 高さが足りないとき（タブバーのある iPhone SE）のキーの下限。
        /// 右の列（÷ × − + =）が 40pt を割らない高さ（(4×49+30−24)/5 ≈ 40.4）。
        static let numberPadMinButtonHeight: CGFloat = 49
        /// 大きい画面でテンキーを伸ばすときの、キー1つの高さの上限。
        static let numberPadMaxButtonHeight: CGFloat = 96
        /// テンキーを伸ばしても、上の内容との間に残すゆとり。
        /// 24 だとレート行の下が空きすぎて見えた（βフィードバック）。
        static let numberPadBreathingRoom: CGFloat = 12
        /// 換算画面の上下の余白（内容の上 4、テンキーの上 4、画面の下 4）に、
        /// テンキーの下端を広告バナーにかぶせないための 8 を足したもの。
        static let convertScreenVerticalPadding: CGFloat = 20
        static let numberPadRowSpacing: CGFloat = 10
        /// Gap between the five keys of the operator column (÷ × − + =).
        /// Tighter than the row spacing so each key stays above 44pt while
        /// the column matches the height of the four digit rows.
        static let operatorColumnSpacing: CGFloat = 6
        static let numberPadCornerRadius: CGFloat = 12
        static let swapButtonSize: CGFloat = 44
    }
}
