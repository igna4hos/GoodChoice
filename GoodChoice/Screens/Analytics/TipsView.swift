import SwiftUI
import WebKit

struct TipsView: View {
    @EnvironmentObject private var store: AppStore

    private var recipe: MockRecipe {
        MockRecipe.best(
            for: store.currentScanHistory,
            products: store.products,
            profile: store.currentProfile,
            localize: { self.store.localized($0) }
        )
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                recipeHeaderCard
                ingredientsCard
                additionalIngredientsCard
                videoSection
            }
            .padding(20)
            .padding(.bottom, 24)
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationTitle(Text("tips.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Subviews

    private var recipeHeaderCard: some View {
        PremiumCard(padding: 20) {
            HStack(spacing: 10) {
                Image(systemName: "fork.knife.circle.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(AppTheme.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("tips.recipe.title").font(.caption).foregroundStyle(.secondary)
                    Text(recipe.title).font(.title3.bold())
                }
                Spacer()
            }
        }
    }

    private var ingredientsCard: some View {
        PremiumCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                Text("tips.ingredients.have").font(.headline)
                ForEach(recipe.ownedIngredients) { ingredient in
                    ingredientRow(ingredient, owned: true)
                }
            }
        }
    }

    private var additionalIngredientsCard: some View {
        PremiumCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                Text("tips.ingredients.buy").font(.headline)
                ForEach(recipe.extraIngredients) { ingredient in
                    ingredientRow(ingredient, owned: false)
                }
            }
        }
    }

    private func ingredientRow(_ ingredient: MockRecipe.TipsIngredient, owned: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: owned ? "checkmark.circle.fill" : "cart.badge.plus")
                .foregroundStyle(owned ? AppTheme.green : AppTheme.orange)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(ingredient.name).font(.subheadline.weight(.semibold))
                if ingredient.isBlocked {
                    Text("tips.stoplist.skip")
                        .font(.caption)
                        .foregroundStyle(AppTheme.red)
                }
            }
            Spacer()
            Text(ingredient.amount)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var videoSection: some View {
        if let videoID = recipe.youtubeVideoID {
            PremiumCard(padding: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("tips.video.title").font(.headline)
                    YouTubePlayerView(videoID: videoID)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
        }
    }
}

// MARK: - YouTube embed

private struct YouTubePlayerView: UIViewRepresentable {
    let videoID: String

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.scrollView.isScrollEnabled = false
        webView.backgroundColor = .black
        webView.isOpaque = false
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        let html = """
        <html>
        <head>
        <meta name="viewport" content="initial-scale=1, maximum-scale=1">
        <style>
        body { margin: 0; background: black; }
        iframe { width: 100%; height: 100vh; border: none; }
        </style>
        </head>
        <body>
        <iframe src="https://www.youtube.com/embed/\(videoID)?playsinline=1&rel=0"
                allowfullscreen
                allow="autoplay; encrypted-media"></iframe>
        </body>
        </html>
        """
        webView.loadHTMLString(html, baseURL: URL(string: "https://www.youtube.com"))
    }
}

// MARK: - Mock recipe engine

struct MockRecipe {
    let title: String
    let ownedIngredients: [TipsIngredient]
    let extraIngredients: [TipsIngredient]
    let youtubeVideoID: String?

    struct TipsIngredient: Identifiable {
        let id = UUID()
        let name: String
        let amount: String
        let isBlocked: Bool
    }

    static func best(
        for history: [ScanRecord],
        products: [Product],
        profile: UserProfile?,
        localize: (String) -> String
    ) -> MockRecipe {
        let scannedBarcodes = Set(history.map(\.productBarcode))
        let scannedProducts = products.filter { scannedBarcodes.contains($0.barcode) }

        let stopTokens: [String] = {
            guard let p = profile else { return [] }
            return (p.allergies + p.intolerances + p.avoidIngredients).map(\.token)
        }()

        let hasYogurt = scannedProducts.contains(where: { $0.kind == .yogurt || $0.kind == .dairy })
        let hasFlakes = scannedProducts.contains(where: { $0.kind == .flakes })

        if hasYogurt {
            return yogurtParfait(stopTokens: stopTokens, localize: localize)
        } else if hasFlakes {
            return granolaBowl(stopTokens: stopTokens, localize: localize)
        } else {
            return simpleSmoothie(stopTokens: stopTokens, localize: localize)
        }
    }

    private static func yogurtParfait(stopTokens: [String], localize: (String) -> String) -> MockRecipe {
        let ownedIngredients: [TipsIngredient] = [
            TipsIngredient(name: localize("product.yogurt.teos.name"), amount: "200 г / 200 g", isBlocked: false),
            TipsIngredient(name: localize("product.flakes.kosmostars.name"), amount: "30 г / 30 g", isBlocked: stopTokens.contains("addedSugar")),
            TipsIngredient(name: localize("product.dairy.biomax.name"), amount: "100 г / 100 g", isBlocked: false)
        ]
        let extraIngredients: [TipsIngredient] = [
            TipsIngredient(name: "Клубника / Strawberries", amount: "100 г", isBlocked: stopTokens.contains("strawberries")),
            TipsIngredient(name: "Мёд / Honey", amount: "1 ч.л.", isBlocked: stopTokens.contains("honey")),
            TipsIngredient(name: "Гранола / Granola", amount: "40 г", isBlocked: false)
        ]
        return MockRecipe(
            title: "Греческий парфе / Greek Parfait",
            ownedIngredients: ownedIngredients,
            extraIngredients: extraIngredients,
            youtubeVideoID: "Pz2QOqPqoRQ"
        )
    }

    private static func granolaBowl(stopTokens: [String], localize: (String) -> String) -> MockRecipe {
        let ownedIngredients: [TipsIngredient] = [
            TipsIngredient(name: localize("product.flakes.khrutka.name"), amount: "50 г / 50 g", isBlocked: stopTokens.contains("gluten")),
            TipsIngredient(name: localize("product.flakes.redprice.name"), amount: "30 г / 30 g", isBlocked: false)
        ]
        let extraIngredients: [TipsIngredient] = [
            TipsIngredient(name: "Молоко / Milk", amount: "150 мл", isBlocked: stopTokens.contains("lactose")),
            TipsIngredient(name: "Банан / Banana", amount: "1 шт.", isBlocked: false),
            TipsIngredient(name: "Корица / Cinnamon", amount: "щепотка", isBlocked: false)
        ]
        return MockRecipe(
            title: "Боул с гранолой / Granola Bowl",
            ownedIngredients: ownedIngredients,
            extraIngredients: extraIngredients,
            youtubeVideoID: "IkGpJwgeCmE"
        )
    }

    private static func simpleSmoothie(stopTokens: [String], localize: (String) -> String) -> MockRecipe {
        let ownedIngredients: [TipsIngredient] = [
            TipsIngredient(name: localize("product.yogurt.activia.name"), amount: "150 г / 150 g", isBlocked: stopTokens.contains("lactose"))
        ]
        let extraIngredients: [TipsIngredient] = [
            TipsIngredient(name: "Замороженные ягоды / Frozen berries", amount: "100 г", isBlocked: stopTokens.contains("strawberries")),
            TipsIngredient(name: "Банан / Banana", amount: "1 шт.", isBlocked: false),
            TipsIngredient(name: "Семена льна / Flax seeds", amount: "1 ст.л.", isBlocked: false)
        ]
        return MockRecipe(
            title: "Смузи / Quick Smoothie",
            ownedIngredients: ownedIngredients,
            extraIngredients: extraIngredients,
            youtubeVideoID: nil
        )
    }
}
