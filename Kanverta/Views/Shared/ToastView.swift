import SwiftUI

/// 操作結果を数秒だけ知らせる帯。表示専用で、いつ出すか・いつ消すかは
/// 呼び出し側が決める。ConvertScreen の重ね表示（ZStack のオーバーレイ）
/// 専用で、offlineBanner のような通常フローの帯とは前提が違う: 下地は
/// 不透明にして下のコンテンツを透けさせず、非対話（呼び出し側で
/// `.allowsHitTesting(false)` を付ける前提）で、アンバーはアイコンにのみ
/// 使う。
struct ToastView: View {
    let icon: String
    let message: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundStyle(Color.kanvertaAmber)
            Text(message)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(.regularMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.kanvertaAmber.opacity(0.1))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.kanvertaAmber.opacity(0.3), lineWidth: 0.5)
                )
        )
    }
}

#Preview {
    ToastView(icon: "star.fill", message: "お気に入りに追加しました")
}
