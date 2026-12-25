import SwiftUI

// MARK: - Local AI page (offline help about the app)

struct WTLocalAIView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @State private var query = ""
    @State private var asked = false
    @State private var entry: LocalAIEntry?

    private var russian: Bool { wtLang.language == .ru }

    var body: some View {
        WTGlassPage {
            WTPageHeader(
                kicker: "URZEXTWEAKS • LOCAL AI",
                title: wtLang.tr("Local AI"),
                subtitle: wtLang.tr("Offline answers about this app — no internet needed.")
            )

            WTSectionCard(header: wtLang.tr("Ask a question"), headerIcon: "text.bubble") {
                HStack(spacing: 8) {
                    TextField(wtLang.tr("Type your question…"), text: $query)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .submitLabel(.send)
                        .onSubmit { ask() }
                    Button {
                        ask()
                    } label: {
                        Text(wtLang.tr("Ask"))
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .wtMenuTopDropIn()

            if asked {
                if let entry {
                    WTSectionCard(header: wtLang.tr("Answer"), headerIcon: "sparkles") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(entry.question(russian: russian))
                                .font(.subheadline.weight(.semibold))
                                .fixedSize(horizontal: false, vertical: true)
                            Text(entry.answer(russian: russian))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                } else {
                    WTSectionCard {
                        Text(wtLang.tr("No answer for that yet. Try one of the suggested questions below."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                    }
                }
            }

            WTSectionCard(header: wtLang.tr("Suggested questions"), headerIcon: "list.bullet") {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(LocalAIBrain.suggestions.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            Divider().padding(.leading, 14)
                        }
                        Button {
                            SoundEffects.playTap()
                            query = item.question(russian: russian)
                            entry = item
                            asked = true
                        } label: {
                            HStack(spacing: 10) {
                                RowIcon(systemImage: "questionmark.bubble")
                                Text(item.question(russian: russian))
                                    .font(.subheadline)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 13)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle(wtLang.tr("Local AI"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func ask() {
        SoundEffects.playTap()
        entry = LocalAIBrain.answer(to: query)
        asked = true
    }
}
