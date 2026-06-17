import SwiftUI

struct AIVerdictView: View {
    @EnvironmentObject private var store: AppStore

    let report: AnalyticsReport

    private var allHistory: [ScanRecord] { store.currentScanHistory }

    private var lowRatedProducts: [Product] {
        var seen = Set<String>()
        return allHistory.compactMap { record -> Product? in
            guard let product = store.product(for: record.productBarcode),
                  seen.insert(product.barcode).inserted else { return nil }
            let score = store.evaluation(for: product).personalizedScore
            return score < 45 ? product : nil
        }
    }

    private var highRatedProducts: [Product] {
        var seen = Set<String>()
        return allHistory.compactMap { record -> Product? in
            guard let product = store.product(for: record.productBarcode),
                  seen.insert(product.barcode).inserted else { return nil }
            let score = store.evaluation(for: product).personalizedScore
            return score >= 75 ? product : nil
        }
    }

    private var otherUsersBuy: String {
        // Simulate "what others buy" data based on categories
        let topCategories = report.categoryAnalytics.prefix(2).map { store.localized($0.category.titleKey) }
        if topCategories.isEmpty { return "—" }
        let others: [String]
        switch report.categoryAnalytics.first?.category {
        case .food:
            others = [store.localized("product.dairy.biomax.name"), store.localized("product.bread.donskoy.name")]
        case .cosmetics:
            others = [store.localized("product.bodywash.nivea.name"), store.localized("product.toothpaste.colgate.name")]
        case .household:
            others = [store.localized("product.cleaner.frosch.name"), store.localized("product.dishsoap.fairy.name")]
        case nil:
            others = [store.localized("product.dairy.biomax.name")]
        }
        return others.joined(separator: ", ")
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                statsSection
                othersSection
                healthImpactSection
            }
            .padding(20)
            .padding(.bottom, 24)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle(Text("analytics.aiverdict.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Stats

    private var statsSection: some View {
        PremiumCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                Text("analytics.aiverdict.stats.title")
                    .font(.headline)

                statRow(
                    icon: "star.fill",
                    color: AppTheme.green,
                    text: store.localized("analytics.aiverdict.highrated.label", highRatedProducts.count)
                )
                statRow(
                    icon: "exclamationmark.triangle.fill",
                    color: AppTheme.orange,
                    text: store.localized("analytics.aiverdict.lowrated.label", lowRatedProducts.count)
                )
                statRow(
                    icon: "chart.bar.fill",
                    color: AppTheme.green,
                    text: store.localized("analytics.aiverdict.avgScore.label", report.averageScore)
                )

                if !lowRatedProducts.isEmpty {
                    Divider()
                    Text("analytics.popup.risky.title")
                        .font(.subheadline.weight(.semibold))

                    ForEach(lowRatedProducts.prefix(3)) { product in
                        let evaluation = store.evaluation(for: product)
                        HStack(spacing: 10) {
                            ProductImageView(imageName: product.imageName, width: 36, height: 36, cornerRadius: 10)
                            Text(store.localized(product.nameKey))
                                .font(.subheadline)
                            Spacer()
                            ScoreBadgeView(score: evaluation.personalizedScore)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Others

    private var othersSection: some View {
        PremiumCard(padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                Text("analytics.aiverdict.others.title")
                    .font(.headline)

                Text(store.localized("analytics.aiverdict.others.message", otherUsersBuy))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Health impact

    private var healthImpactSection: some View {
        PremiumCard(padding: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "heart.text.clipboard.fill")
                        .foregroundStyle(AppTheme.orange)
                    Text("analytics.aiverdict.health.title")
                        .font(.headline)
                }

                Text(store.localized("analytics.aiverdict.health.message", lowRatedProducts.count))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if !lowRatedProducts.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(lowRatedProducts.prefix(3).enumerated()), id: \.offset) { _, product in
                            let eval = store.evaluation(for: product)
                            if !eval.warnings.isEmpty {
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "circle.fill")
                                        .font(.system(size: 6))
                                        .foregroundStyle(AppTheme.orange)
                                        .padding(.top, 6)
                                    Text(store.localized(product.nameKey) + ": " + warningText(eval))
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func statRow(icon: String, color: Color, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(color)
                .frame(width: 20)
            Text(text)
                .font(.subheadline)
        }
    }

    private func displayTitle(for reason: EvaluationReason) -> String {
        if let key = reason.titleKey { return store.localized(key) }
        return reason.customValue ?? store.localized("profile.custom.unknown")
    }

    private func warningText(_ evaluation: ProductEvaluation) -> String {
        evaluation.warnings.prefix(2).map { reason in
            switch reason.kind {
            case .allergy: return store.localized("reason.allergy", displayTitle(for: reason))
            case .intolerance: return store.localized("reason.intolerance", displayTitle(for: reason))
            case .avoidIngredient: return store.localized("reason.avoidIngredient", displayTitle(for: reason))
            case .glutenSensitivity: return store.localized("reason.glutenSensitivity")
            case .sugarTracking: return store.localized("reason.sugarTracking", reason.numericValue ?? 0)
            }
        }.joined(separator: "; ")
    }
}
