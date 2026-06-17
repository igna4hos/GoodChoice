import SwiftUI

struct ManualProductEntryView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let onAdd: (String) -> Void

    @State private var productName = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                PremiumCard(padding: 20) {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("scan.manual.hint")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        TextField(LocalizedStringKey("scan.manual.placeholder"), text: $productName)
                            .font(.headline)
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.black.opacity(0.05))
                            )
                            .focused($isFocused)
                            .submitLabel(.done)
                            .onSubmit { addIfValid() }
                    }
                }

                Button {
                    addIfValid()
                } label: {
                    Text("scan.manual.add")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(
                            AppTheme.premiumGradient,
                            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                        )
                }
                .disabled(productName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer()
            }
            .padding(20)
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle(Text("scan.manual.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("scan.manual.cancel") { dismiss() }
                }
            }
            .onAppear { isFocused = true }
        }
    }

    private func addIfValid() {
        let trimmed = productName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        onAdd(trimmed)
    }
}
