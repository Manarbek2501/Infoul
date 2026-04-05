import SwiftUI

private enum MentorMainTab: String, CaseIterable {
    case checkins = "Чек-ины"
    case chat = "Чат с ИИ"
}

struct MentorView: View {
    @Environment(PlanStore.self) private var store
    @Environment(AppPreferences.self) private var prefs
    @State private var mainTab: MentorMainTab = .checkins
    @State private var selectedSlot: CheckInSlot?
    @State private var moodLevel = 3
    @State private var energyLevel = 3
    @State private var userMessage = ""
    @State private var mentorReply: String?
    @State private var showReply = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $mainTab) {
                    ForEach(MentorMainTab.allCases, id: \.self) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.top, 8)

                if mainTab == .checkins {
                    checkInsContent
                } else {
                    MentorChatView()
                }
            }
            .background(prefs.canvasBackground)
            .navigationTitle("Ментор")
            .toolbar {
                if mainTab == .chat {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Очистить чат") {
                            store.clearChatMessages()
                        }
                        .font(.subheadline)
                    }
                }
            }
            .sheet(item: $selectedSlot) { slot in
                checkInSheet(slot: slot)
            }
            .alert("Ответ ментора", isPresented: $showReply) {
                Button("OK", role: .cancel) {
                    mentorReply = nil
                }
            } message: {
                Text(mentorReply ?? "")
            }
        }
    }

    private var checkInsContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Три разговора в день (утро, день, вечер): ментор ведёт себя как коуч — настроение, энергия и при необходимости корректировка плана.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .infoulCard(cornerRadius: 18)

                ForEach(CheckInSlot.allCases) { slot in
                    slotRow(slot)
                }

                if !store.checkIns.sorted(by: { $0.date > $1.date }).prefix(5).isEmpty {
                    Text("Недавние ответы")
                        .font(.headline)
                        .padding(.top, 8)
                    ForEach(store.checkIns.sorted(by: { $0.date > $1.date }).prefix(5)) { r in
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(r.slot.titleRu) · \(r.date.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(r.mentorReply)
                                .font(.subheadline)
                        }
                        .infoulCard(cornerRadius: 16)
                    }
                }
            }
            .padding()
        }
    }

    private func slotRow(_ slot: CheckInSlot) -> some View {
        let done = store.checkInCompleted(for: slot)
        return Button {
            selectedSlot = slot
            moodLevel = 3
            energyLevel = 3
            userMessage = ""
        } label: {
            HStack {
                Image(systemName: slot.symbolName)
                    .font(.title2)
                    .foregroundStyle(prefs.accent)
                    .frame(width: 40)
                VStack(alignment: .leading, spacing: 4) {
                    Text(slot.titleRu)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(slot.timeRangeRu)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if done {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }
            .infoulCard(cornerRadius: 18)
        }
        .buttonStyle(.plain)
    }

    private func checkInSheet(slot: CheckInSlot) -> some View {
        NavigationStack {
            Form {
                Section("Как ты сейчас?") {
                    Picker("Настроение", selection: $moodLevel) {
                        ForEach(1...5, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Picker("Энергия", selection: $energyLevel) {
                        ForEach(1...5, id: \.self) { Text("\($0)").tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Коротко своими словами") {
                    TextField("Что на душе, что мешает или заряжает?", text: $userMessage, axis: .vertical)
                        .lineLimit(2...5)
                }
            }
            .navigationTitle(slot.titleRu)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { selectedSlot = nil }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Отправить") {
                        let summary = store.horizonPlan?.text
                        let reply = MentorService.reply(
                            slot: slot,
                            mood: moodLevel,
                            energy: energyLevel,
                            userMessage: userMessage,
                            planSummary: summary
                        )
                        let record = CheckInRecord(
                            slot: slot,
                            mood: moodLevel,
                            energy: energyLevel,
                            userMessage: userMessage,
                            mentorReply: reply
                        )
                        store.addCheckIn(record)
                        store.addMood(MoodEntry(mood: moodLevel, energy: energyLevel))
                        selectedSlot = nil
                        mentorReply = reply
                        showReply = true
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview {
    MentorView()
        .environment(PlanStore())
        .environment(AppPreferences())
}
