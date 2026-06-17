import SwiftUI

struct QRCartSheet: View {
    @EnvironmentObject private var store: AppStore

    let cart: QRCart
    let onClose: () -> Void

    @State private var selectedEvaluation: ProductEvaluation?
    @State private var addedToHistory = false

    var products: [Product] {
        cart.productBarcodes.compactMap { store.product(for: $0) }
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    cartSummaryHeader

                    ForEach(products) { product in
                        let evaluation = store.evaluation(for: product)
                        Button {
                            selectedEvaluation = evaluation
                        } label: {
                            cartItemRow(product: product, evaluation: evaluation)
                        }
                        .buttonStyle(.plain)
                    }

                    if !addedToHistory {
                        addButton
                    } else {
                        addedConfirmation
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
            .background(AppTheme.background.ignoresSafeArea())
            .navigationTitle(Text("scan.qr.cart.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("scan.qr.cart.close") { onClose() }
                }
            }
            .sheet(item: $selectedEvaluation) { evaluation in
                ProductEvaluationSheet(
                    evaluation: evaluation,
                    onClose: { selectedEvaluation = nil },
                    onContinueScanning: { selectedEvaluation = nil },
                    onShowHistory: {
                        selectedEvaluation = nil
                        onClose()
                        store.selectedTab = .history
                    }
                )
                .environmentObject(store)
            }
        }
    }

    private var cartSummaryHeader: some View {
        PremiumCard(padding: 18) {
            HStack(spacing: 14) {
                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(AppTheme.green)

                VStack(alignment: .leading, spacing: 4) {
                    Text(store.localized(cart.nameKey))
                        .font(.headline)
                    Text(store.localized("scan.qr.cart.items", products.count))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
        }
    }

    private func cartItemRow(product: Product, evaluation: ProductEvaluation) -> some View {
        PremiumCard(padding: 14) {
            HStack(spacing: 12) {
                ProductImageView(imageName: product.imageName, width: 52, height: 52, cornerRadius: 14)

                VStack(alignment: .leading, spacing: 4) {
                    Text(store.localized(product.nameKey))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Text(store.localized(product.category.titleKey))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                ScoreBadgeView(score: evaluation.personalizedScore)
            }
        }
    }

    private var addButton: some View {
        Button {
            store.addCartToHistory(cart.productBarcodes)
            addedToHistory = true
        } label: {
            Text("scan.qr.cart.add")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(AppTheme.premiumGradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private var addedConfirmation: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(AppTheme.green)
            Text(store.localized("analytics.insight.balance.title"))
                .font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(AppTheme.green.opacity(0.12))
        )
    }
}
