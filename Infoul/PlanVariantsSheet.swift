import SwiftUI

struct PlanVariantsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppPreferences.self) private var prefs

    let mentorMessage: String
    let variants: [PlanVariant]
    @Binding var userWish: String
    var isLoading: Bool
    var onPick: (PlanVariant) -> Void
    var onRefresh: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(mentorMessage)
                        .font(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .infoulCard(cornerRadius: 18)

                    Text("Пожелание к плану (учтётся при обновлении)")
                        .font(.subheadline.weight(.semibold))
                    TextField("Например: больше времени на учёбу, без звонков после 20:00…", text: $userWish, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.tertiarySystemFill)))

                    Button {
                        onRefresh()
                    } label: {
                        HStack {
                            if isLoading {
                                ProgressView()
                            }
                            Text("Обновить варианты с учётом пожелания")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(prefs.accent)
                    .disabled(isLoading)

                    Text("Выбери один из вариантов")
                        .font(.headline)
                        .padding(.top, 8)

                    ForEach(variants) { v in
                        Button {
                            onPick(v)
                            dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(v.title)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                ForEach(v.taskTitles, id: \.self) { t in
                                    Text("• \(t)")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .infoulCard(cornerRadius: 18)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .background(prefs.canvasBackground)
            .navigationTitle("Варианты плана")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}
