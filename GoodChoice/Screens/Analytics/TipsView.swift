import SwiftUI

struct TipsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.openURL) private var openURL

    private var recipes: [MockRecipe] {
        MockRecipe.all(
            for: store.currentScanHistory,
            products: store.products,
            profile: store.currentProfile,
            localize: { self.store.localized($0) }
        )
    }

    @State private var selectedIndex: Int = 0

    private var recipe: MockRecipe {
        guard !recipes.isEmpty else { return MockRecipe.fallback(localize: { store.localized($0) }) }
        let idx = selectedIndex % recipes.count
        return recipes[idx]
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 20) {
                if recipes.count > 1 {
                    recipePicker
                }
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

    private var recipePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(recipes.enumerated()), id: \.offset) { idx, r in
                    Button {
                        selectedIndex = idx
                    } label: {
                        Text(r.title)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .fill(selectedIndex == idx ? AppTheme.green.opacity(0.18) : Color.black.opacity(0.06))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .stroke(selectedIndex == idx ? AppTheme.green : Color.clear, lineWidth: 1.5)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
        }
        .padding(.horizontal, -20)
    }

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
                    Button {
                        if let url = URL(string: "https://www.youtube.com/watch?v=\(videoID)") {
                            openURL(url)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "play.rectangle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(AppTheme.red)
                            Text("tips.video.watch")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "arrow.up.forward.square")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.black.opacity(0.05))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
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

    static func all(
        for history: [ScanRecord],
        products: [Product],
        profile: UserProfile?,
        localize: (String) -> String
    ) -> [MockRecipe] {
        let scannedBarcodes = Set(history.map(\.productBarcode))
        let scannedProducts = products.filter { scannedBarcodes.contains($0.barcode) }

        let stopTokens: [String] = {
            guard let p = profile else { return [] }
            return (p.allergies + p.intolerances + p.avoidIngredients).map(\.token)
        }()

        let hasKind: (ProductKind) -> Bool = { kind in
            scannedProducts.contains(where: { $0.kind == kind })
        }

        var result: [MockRecipe] = []

        if hasKind(.pasta) && hasKind(.ham) {
            result.append(pastaWithHam(stopTokens: stopTokens, localize: localize))
        }
        if hasKind(.caesar) && hasKind(.ham) {
            result.append(caesarWithHam(stopTokens: stopTokens, localize: localize))
        }
        if hasKind(.pasta) {
            result.append(pastaAlio(stopTokens: stopTokens, localize: localize))
        }
        if hasKind(.ham) && result.isEmpty {
            result.append(hamSandwich(stopTokens: stopTokens, localize: localize))
        }
        if hasKind(.caesar) && result.count < 2 {
            result.append(caesarSalad(stopTokens: stopTokens, localize: localize))
        }

        if result.isEmpty {
            result.append(fallback(localize: localize))
        }

        return result
    }

    static func best(
        for history: [ScanRecord],
        products: [Product],
        profile: UserProfile?,
        localize: (String) -> String
    ) -> MockRecipe {
        all(for: history, products: products, profile: profile, localize: localize).first
            ?? fallback(localize: localize)
    }

    static func fallback(localize: (String) -> String) -> MockRecipe {
        MockRecipe(
            title: localize("tips.recipe.fallback.title"),
            ownedIngredients: [
                TipsIngredient(name: localize("tips.ingredient.pasta"), amount: "200 г", isBlocked: false)
            ],
            extraIngredients: [
                TipsIngredient(name: localize("tips.ingredient.oliveoil"), amount: "2 ст.л.", isBlocked: false),
                TipsIngredient(name: localize("tips.ingredient.garlic"), amount: "2 зубчика", isBlocked: false),
                TipsIngredient(name: localize("tips.ingredient.parmesan"), amount: "30 г", isBlocked: false)
            ],
            youtubeVideoID: "Rf6PVwLbhF4"
        )
    }

    private static func pastaWithHam(stopTokens: [String], localize: (String) -> String) -> MockRecipe {
        MockRecipe(
            title: localize("tips.recipe.pasta_ham.title"),
            ownedIngredients: [
                TipsIngredient(name: localize("tips.ingredient.pasta"), amount: "200 г", isBlocked: stopTokens.contains("gluten") || stopTokens.contains("wheat")),
                TipsIngredient(name: localize("tips.ingredient.ham"), amount: "100 г", isBlocked: false)
            ],
            extraIngredients: [
                TipsIngredient(name: localize("tips.ingredient.cream"), amount: "100 мл", isBlocked: stopTokens.contains("lactose")),
                TipsIngredient(name: localize("tips.ingredient.parmesan"), amount: "30 г", isBlocked: stopTokens.contains("lactose")),
                TipsIngredient(name: localize("tips.ingredient.garlic"), amount: "2 зубчика", isBlocked: false)
            ],
            youtubeVideoID: "D_2DBLAt57c"
        )
    }

    private static func caesarWithHam(stopTokens: [String], localize: (String) -> String) -> MockRecipe {
        MockRecipe(
            title: localize("tips.recipe.caesar_ham.title"),
            ownedIngredients: [
                TipsIngredient(name: localize("tips.ingredient.caesar"), amount: "1 упаковка", isBlocked: false),
                TipsIngredient(name: localize("tips.ingredient.ham"), amount: "80 г", isBlocked: false)
            ],
            extraIngredients: [
                TipsIngredient(name: localize("tips.ingredient.croutons"), amount: "50 г", isBlocked: stopTokens.contains("gluten")),
                TipsIngredient(name: localize("tips.ingredient.parmesan"), amount: "25 г", isBlocked: stopTokens.contains("lactose"))
            ],
            youtubeVideoID: "axFqShumP6k"
        )
    }

    private static func pastaAlio(stopTokens: [String], localize: (String) -> String) -> MockRecipe {
        MockRecipe(
            title: localize("tips.recipe.pasta_alio.title"),
            ownedIngredients: [
                TipsIngredient(name: localize("tips.ingredient.pasta"), amount: "200 г", isBlocked: stopTokens.contains("gluten") || stopTokens.contains("wheat"))
            ],
            extraIngredients: [
                TipsIngredient(name: localize("tips.ingredient.oliveoil"), amount: "3 ст.л.", isBlocked: false),
                TipsIngredient(name: localize("tips.ingredient.garlic"), amount: "3 зубчика", isBlocked: false),
                TipsIngredient(name: localize("tips.ingredient.chili"), amount: "½ шт.", isBlocked: false),
                TipsIngredient(name: localize("tips.ingredient.parsley"), amount: "пучок", isBlocked: false)
            ],
            youtubeVideoID: "Rf6PVwLbhF4"
        )
    }

    private static func hamSandwich(stopTokens: [String], localize: (String) -> String) -> MockRecipe {
        MockRecipe(
            title: localize("tips.recipe.ham_sandwich.title"),
            ownedIngredients: [
                TipsIngredient(name: localize("tips.ingredient.ham"), amount: "80 г", isBlocked: false)
            ],
            extraIngredients: [
                TipsIngredient(name: localize("tips.ingredient.bread"), amount: "2 ломтика", isBlocked: stopTokens.contains("gluten")),
                TipsIngredient(name: localize("tips.ingredient.lettuce"), amount: "2 листа", isBlocked: false),
                TipsIngredient(name: localize("tips.ingredient.cheese"), amount: "30 г", isBlocked: stopTokens.contains("lactose"))
            ],
            youtubeVideoID: nil
        )
    }

    private static func caesarSalad(stopTokens: [String], localize: (String) -> String) -> MockRecipe {
        MockRecipe(
            title: localize("tips.recipe.caesar.title"),
            ownedIngredients: [
                TipsIngredient(name: localize("tips.ingredient.caesar"), amount: "1 упаковка", isBlocked: false)
            ],
            extraIngredients: [
                TipsIngredient(name: localize("tips.ingredient.chicken"), amount: "150 г", isBlocked: false),
                TipsIngredient(name: localize("tips.ingredient.croutons"), amount: "40 г", isBlocked: stopTokens.contains("gluten")),
                TipsIngredient(name: localize("tips.ingredient.parmesan"), amount: "20 г", isBlocked: stopTokens.contains("lactose"))
            ],
            youtubeVideoID: "axFqShumP6k"
        )
    }
}
