import SwiftUI

/// Карточки и скругления (цвета темы — через `AppPreferences`).
struct InfoulCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .shadow(color: Color.black.opacity(0.06), radius: 14, x: 0, y: 6)
            )
    }
}

extension View {
    func infoulCard(cornerRadius: CGFloat = 22) -> some View {
        modifier(InfoulCardModifier(cornerRadius: cornerRadius))
    }
}
