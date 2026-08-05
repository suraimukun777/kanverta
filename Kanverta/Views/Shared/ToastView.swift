import SwiftUI

/// 操作結果を数秒だけ知らせる帯。表示専用で、いつ出すか・いつ消すかは
/// 呼び出し側が決める。見た目は ConvertScreen の offlineBanner に合わせて
/// あり、新しい色や角丸を持ち込まない。
struct ToastView: View {
    let icon: String
    let message: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption)
            Text(message)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(Color.kanvertaAmber)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.kanvertaAmber.opacity(0.1))
                .strokeBorder(Color.kanvertaAmber.opacity(0.3), lineWidth: 0.5)
        )
    }
}

#Preview {
    ToastView(icon: "star.fill", message: "お気に入りに追加しました")
}
