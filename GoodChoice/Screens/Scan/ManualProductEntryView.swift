import SwiftUI

struct ProductSearchView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let onSelect: (Product) -> Void

    @State private var query = ""
    @FocusState private var focused: Bool

    private var results: [Product] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return store.hypeProducts()
        }
        return store.searchProducts(query: trimmed)
    }

    private var sectionTitle: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? store.localized("search.hype.title")
            : store.localized("search.results.title")
    }

    var body: some View {
        NavigationStack {
            List {
                if results.isEmpty {
                    Section {
                        HStack {
                            Spacer()
                            Text("history.empty.search")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 20)
                            Spacer()
                        }
                        .listRowBackground(Color.clear)
                    }
                } else {
                    Section(sectionTitle) {
                        ForEach(results) { product in
                            Button {
                                onSelect(product)
                            } label: {
                                ProductSearchRow(product: product)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(AppTheme.background)
            .navigationTitle(Text("search.title"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("search.placeholder"))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("search.cancel") { dismiss() }
                }
            }
            .onAppear { focused = true }
        }
    }
}

private struct ProductSearchRow: View {
    @EnvironmentObject private var store: AppStore
    let product: Product

    var body: some View {
        HStack(spacing: 12) {
            ProductImageView(imageName: product.imageName, width: 44, height: 44, cornerRadius: 12)

            VStack(alignment: .leading, spacing: 2) {
                Text(store.localized(product.nameKey))
                    .font(.subheadline.weight(.semibold))
                Text(store.localized(product.category.titleKey))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            ScoreBadgeView(score: store.evaluation(for: product).personalizedScore)
        }
        .padding(.vertical, 4)
    }
}
