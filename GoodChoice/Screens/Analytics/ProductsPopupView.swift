import SwiftUI

struct ProductsPopupView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let titleKey: String
    let emptyKey: String
    let products: [Product]

    private var uniqueProducts: [Product] {
        var seen = Set<String>()
        return products.filter { seen.insert($0.barcode).inserted }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    if uniqueProducts.isEmpty {
                        PremiumCard(padding: 20) {
                            Text(LocalizedStringKey(emptyKey))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    } else {
                        ForEach(uniqueProducts) { product in
                            let evaluation = store.evaluation(for: product)
                            PremiumCard(padding: 14) {
                                HStack(spacing: 12) {
                                    ProductImageView(imageName: product.imageName, width: 52, height: 52, cornerRadius: 14)

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(store.localized(product.nameKey))
                                            .font(.subheadline.weight(.semibold))
                                            .lineLimit(2)
                                        Text(store.localized(product.category.titleKey))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    ScoreBadgeView(score: evaluation.personalizedScore)
                                }
                            }
                        }
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle(Text(LocalizedStringKey(titleKey)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("action.close") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
