import SwiftUI

struct BusinessModelView: View {
    @Environment(AppPreferences.self) private var prefs

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Infoul")
                    .font(.title2.weight(.bold))
                Text("Канва бизнес-модели — единый источник смысла продукта для команды и пользователей.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                ForEach(BusinessModelContent.blocks) { block in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(block.title)
                            .font(.headline)
                        ForEach(block.lines, id: \.self) { line in
                            HStack(alignment: .top, spacing: 8) {
                                Text("•")
                                    .foregroundStyle(.secondary)
                                Text(line)
                                    .font(.body)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .infoulCard()
                }
            }
            .padding()
        }
        .background(prefs.canvasBackground)
        .navigationTitle(BusinessModelContent.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        BusinessModelView()
    }
    .environment(AppPreferences())
}
