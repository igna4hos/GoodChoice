import Charts
import SwiftUI

struct AnalyticsView: View {
    @EnvironmentObject private var store: AppStore

    @State private var selectedPeriod: AnalyticsPeriod = .week
    @State private var selectedCategory: ProductCategory?
    @State private var showingPaywall = false
    @State private var showingRiskyPopup = false
    @State private var showingHealthyPopup = false
    @State private var showingAIVerdict = false
    @State private var showingTips = false

    var report: AnalyticsReport {
        store.analyticsReport(period: selectedPeriod, category: selectedCategory)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    if store.isSignedIn {
                        header
                        summaryCards
                        if selectedCategory == nil {
                            pieChartCard
                                .id("pieChart")
                        }
                        trendCard
                            .id("trendChart")
                        categoryCard
                        insightGrid(proxy: proxy)
                        topProductsCard
                    } else {
                        signedOutState
                    }
                }
                .padding(20)
                .padding(.bottom, 24)
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle(Text("analytics.title"))
        .toolbar {
            if store.currentTier == .free {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingPaywall = true
                    } label: {
                        Image(systemName: "crown.fill")
                            .foregroundStyle(AppTheme.orange)
                    }
                }
            }
        }
        .sheet(isPresented: $showingPaywall) {
            PaywallView().environmentObject(store)
        }
        .sheet(isPresented: $showingRiskyPopup) {
            ProductsPopupView(
                titleKey: "analytics.popup.risky.title",
                emptyKey: "analytics.popup.risky.empty",
                products: riskyProducts
            )
            .environmentObject(store)
        }
        .sheet(isPresented: $showingHealthyPopup) {
            ProductsPopupView(
                titleKey: "analytics.popup.healthy.title",
                emptyKey: "analytics.popup.healthy.empty",
                products: healthyProducts
            )
            .environmentObject(store)
        }
        .navigationDestination(isPresented: $showingAIVerdict) {
            AIVerdictView(report: report)
                .environmentObject(store)
        }
        .navigationDestination(isPresented: $showingTips) {
            TipsView()
                .environmentObject(store)
        }
    }

    // MARK: - Insight card grid (3 rows × 2)

    private func insightGrid(proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("analytics.insights.title")
                .font(.headline)
                .padding(.horizontal, 2)

            let rows: [[AnalyticsInsightType]] = [
                [.trend, .mainCategory],
                [.riskControl, .healthyBalance],
                [.aiVerdict, .tips]
            ]

            ForEach(rows, id: \.self) { row in
                HStack(spacing: 14) {
                    ForEach(row, id: \.self) { type in
                        if let insight = report.insights.first(where: { $0.type == type }) {
                            let locked = insight.isPremiumOnly && store.currentTier == .free
                            insightCard(insight: insight, locked: locked, type: type, proxy: proxy)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func insightCard(
        insight: AnalyticsInsight,
        locked: Bool,
        type: AnalyticsInsightType,
        proxy: ScrollViewProxy
    ) -> some View {
        Button {
            handleInsightTap(type: type, locked: locked, proxy: proxy)
        } label: {
            InsightCardView(insight: insight, locked: locked)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    private func handleInsightTap(type: AnalyticsInsightType, locked: Bool, proxy: ScrollViewProxy) {
        switch type {
        case .trend:
            withAnimation { proxy.scrollTo("trendChart", anchor: .top) }
        case .mainCategory:
            if selectedCategory == nil {
                withAnimation { proxy.scrollTo("pieChart", anchor: .top) }
            }
        case .riskControl:
            showingRiskyPopup = true
        case .healthyBalance:
            showingHealthyPopup = true
        case .aiVerdict:
            if locked {
                showingPaywall = true
            } else {
                showingAIVerdict = true
            }
        case .tips:
            if locked {
                showingPaywall = true
            } else {
                showingTips = true
            }
        }
    }

    // MARK: - Popup data

    private var riskyProducts: [Product] {
        store.currentScanHistory.compactMap { record -> Product? in
            guard let product = store.product(for: record.productBarcode) else { return nil }
            let score = store.evaluation(for: product).personalizedScore
            return score < 45 ? product : nil
        }
    }

    private var healthyProducts: [Product] {
        store.currentScanHistory.compactMap { record -> Product? in
            guard let product = store.product(for: record.productBarcode) else { return nil }
            let score = store.evaluation(for: product).personalizedScore
            return score >= 75 ? product : nil
        }
    }

    // MARK: - Subviews

    private var header: some View {
        VStack(spacing: 16) {
            Picker("analytics.period.title", selection: $selectedPeriod) {
                ForEach(AnalyticsPeriod.allCases) { period in
                    Text(LocalizedStringKey(period.titleKey)).tag(period)
                }
            }
            .pickerStyle(.segmented)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    categoryChip(title: store.localized("analytics.filter.all"), selected: selectedCategory == nil) {
                        selectedCategory = nil
                    }
                    ForEach(ProductCategory.allCases) { category in
                        categoryChip(title: store.localized(category.titleKey), selected: selectedCategory == category) {
                            selectedCategory = category
                        }
                    }
                }
            }
        }
    }

    private var summaryCards: some View {
        HStack(spacing: 14) {
            summaryCard(
                title: store.localized("analytics.card.average"),
                value: "\(report.averageScore)",
                detail: store.localized("analytics.card.average.detail"),
                tint: AppTheme.green
            )
            summaryCard(
                title: store.localized("analytics.card.risky"),
                value: "\(report.riskyCount)",
                detail: store.localized("analytics.card.risky.detail"),
                tint: AppTheme.orange
            )
        }
    }

    private var pieChartCard: some View {
        PremiumCard(padding: 20) {
            VStack(alignment: .leading, spacing: 18) {
                Text("analytics.pie.title").font(.headline)

                if report.categoryAnalytics.isEmpty {
                    Text("analytics.empty").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    Chart(report.categoryAnalytics) { item in
                        SectorMark(
                            angle: .value("Scans", item.scanCount),
                            innerRadius: .ratio(0.55),
                            angularInset: 2.5
                        )
                        .foregroundStyle(color(for: item.category))
                    }
                    .frame(height: 220)

                    VStack(spacing: 10) {
                        ForEach(report.categoryAnalytics) { item in
                            HStack {
                                Circle().fill(color(for: item.category)).frame(width: 10, height: 10)
                                Text(store.localized(item.category.titleKey)).font(.subheadline)
                                Spacer()
                                Text(store.localized("analytics.category.count", item.scanCount))
                                    .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    private var trendCard: some View {
        PremiumCard(padding: 20) {
            VStack(alignment: .leading, spacing: 18) {
                Text("analytics.chart.title").font(.headline)

                if report.trend.isEmpty {
                    Text("analytics.empty").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    Chart(report.trend) { point in
                        LineMark(x: .value("Date", point.date), y: .value("Score", point.averageScore))
                            .foregroundStyle(AppTheme.green)
                            .interpolationMethod(.catmullRom)
                        AreaMark(x: .value("Date", point.date), y: .value("Score", point.averageScore))
                            .foregroundStyle(LinearGradient(
                                colors: [AppTheme.green.opacity(0.18), .clear],
                                startPoint: .top, endPoint: .bottom
                            ))
                            .interpolationMethod(.catmullRom)
                    }
                    .frame(height: 200)
                    .chartYScale(domain: 0...100)

                    Text(store.localized("analytics.delta", report.scoreDelta))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(report.scoreDelta >= 0 ? AppTheme.green : AppTheme.red)
                }
            }
        }
    }

    private var categoryCard: some View {
        PremiumCard(padding: 20) {
            VStack(alignment: .leading, spacing: 18) {
                Text("analytics.category.title").font(.headline)

                ForEach(report.categoryAnalytics) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(store.localized(item.category.titleKey)).font(.subheadline.weight(.semibold))
                            Spacer()
                            Text("\(Int(item.averageScore))").font(.subheadline.bold()).foregroundStyle(AppTheme.green)
                        }
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                Capsule(style: .continuous).fill(Color.black.opacity(0.06))
                                Capsule(style: .continuous)
                                    .fill(AppTheme.premiumGradient)
                                    .frame(width: geometry.size.width * CGFloat(item.averageScore / 100.0))
                            }
                        }
                        .frame(height: 10)
                    }
                }
            }
        }
    }

    private var topProductsCard: some View {
        PremiumCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                Text("analytics.products.title").font(.headline)

                ForEach(report.frequentProducts) { item in
                    HStack(spacing: 12) {
                        ProductImageView(imageName: item.product.imageName, width: 48, height: 48, cornerRadius: 14)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(store.localized(item.product.nameKey)).font(.subheadline.weight(.semibold))
                            Text(store.localized(item.product.category.titleKey)).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(store.localized("analytics.products.count", item.count))
                            .font(.caption.weight(.semibold)).foregroundStyle(AppTheme.orange)
                    }
                }
            }
        }
    }

    private var signedOutState: some View {
        PremiumCard(padding: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text("analytics.signedOut.title").font(.headline)
                Text("analytics.signedOut.message").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func categoryChip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? .white : .primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    Capsule(style: .continuous)
                        .fill(selected ? AppTheme.orange : Color.white)
                        .shadow(color: AppTheme.subtleShadow.opacity(selected ? 0 : 1), radius: 8, x: 0, y: 5)
                )
        }
        .buttonStyle(.plain)
    }

    private func summaryCard(title: String, value: String, detail: String, tint: Color) -> some View {
        PremiumCard(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.subheadline).foregroundStyle(.secondary)
                Text(value).font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(tint)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func color(for category: ProductCategory) -> Color {
        switch category {
        case .food: return AppTheme.green
        case .household: return AppTheme.orange
        case .cosmetics: return Color(red: 0.96, green: 0.45, blue: 0.34)
        }
    }
}

extension AnalyticsInsightType: Hashable {}
