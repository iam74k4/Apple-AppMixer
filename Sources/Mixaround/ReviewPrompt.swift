import Foundation

// App Store の評価のお願いを、いつ出すかの判断。
//
// 出す画面は OS のもので、実際に出るかと回数の上限（1 年に 3 回）も OS が決める。
// ここで決めるのは「頼んでよい時機か」だけ。使い始めの人や、うまく動いていない
// 人には頼まない。

/// 評価のお願いの記録。UserDefaults に JSON で残す。
struct ReviewPrompt: Codable, Equatable {
    /// 音を調整した日がこれだけたまったら頼む。
    static let requiredDays = 5
    /// 最後の操作からこれだけ手が止まったら頼む。操作の途中に割り込まない。
    static let quietDelay: TimeInterval = 2

    /// 音を調整した日の数。同じ日は何度動かしても 1 日と数える。
    private(set) var days = 0
    /// 最後に数えた日（例 "2026-12-28"）。
    private(set) var lastDay: String?
    /// 最後に頼んだ版。同じ版では 2 度頼まない。
    private(set) var askedVersion: String?

    /// 音の調整が効いたときに呼ぶ。
    mutating func recordAdjustment(on date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        guard day != lastDay else { return }
        lastDay = day
        days += 1
    }

    /// いま頼んでよいか。
    /// - Parameters:
    ///   - isShowing: ポップオーバーが画面に出ているか。閉じたあとに突然出さない。
    ///   - hasTrouble: 許可が無い、音が反映できないなど、困っている最中か。
    func shouldAsk(version: String, isShowing: Bool, hasTrouble: Bool) -> Bool {
        isShowing && !hasTrouble && days >= Self.requiredDays && askedVersion != version
    }

    mutating func markAsked(version: String) {
        askedVersion = version
    }
}
