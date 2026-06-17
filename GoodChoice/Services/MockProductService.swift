import Foundation

final class MockProductService {
    private(set) var allProducts: [Product]

    var qrCarts: [QRCart] {
        [
            QRCart(nameKey: "qr.cart.vkusvill", productBarcodes: ["460200000006", "460200000023", "460200000025", "460200000008"]),
            QRCart(nameKey: "qr.cart.lavka", productBarcodes: ["460200000021", "460200000022", "460200000016", "460200000030"]),
            QRCart(nameKey: "qr.cart.sports", productBarcodes: ["460200000012", "460200000002", "460200000031", "460200000006"]),
            QRCart(nameKey: "qr.cart.family", productBarcodes: ["460200000001", "460200000007", "460200000019", "460200000013", "460200000024"])
        ]
    }

    init(products: [Product] = MockProductService.makeProducts()) {
        self.allProducts = products
    }

    var scannableProducts: [Product] {
        allProducts.filter { $0.kind != .manual }
    }

    func product(for barcode: String) -> Product? {
        allProducts.first(where: { $0.barcode == barcode })
    }

    func mockScanProduct(index: Int) -> Product {
        let products = scannableProducts
        let safeIndex = max(0, index) % max(products.count, 1)
        return products[safeIndex]
    }

    func makeManualProduct(name: String) -> Product {
        let barcode = "manual-\(UUID().uuidString)"
        let product = Product(
            barcode: barcode,
            nameKey: name,
            imageName: "products.yogurt.teos",
            category: .food,
            kind: .manual,
            genericScore: 70,
            descriptionKey: "product.manual.description",
            highlightKeys: [],
            sensitivityTokens: [],
            details: .food(NutritionFacts(calories: 0, proteins: 0, fats: 0, carbohydrates: 0, sugar: nil)),
            alternativeSuggestions: []
        )
        allProducts.append(product)
        return product
    }

    func evaluate(product: Product, profile: UserProfile?, includeAlternatives: Bool = true) -> ProductEvaluation {
        var score = product.genericScore
        var warnings: [EvaluationReason] = []

        if let profile {
            let tokens = Set(product.sensitivityTokens.map(HealthPreference.normalized))

            for preference in profile.allergies where tokens.contains(preference.token) {
                score -= 34
                warnings.append(EvaluationReason(kind: .allergy, titleKey: preference.titleKey, customValue: preference.customValue))
            }

            for preference in profile.intolerances where tokens.contains(preference.token) {
                score -= 22
                warnings.append(EvaluationReason(kind: .intolerance, titleKey: preference.titleKey, customValue: preference.customValue))
            }

            for preference in profile.avoidIngredients where tokens.contains(preference.token) {
                score -= 14
                warnings.append(EvaluationReason(kind: .avoidIngredient, titleKey: preference.titleKey, customValue: preference.customValue))
            }

            if profile.glutenSensitivity, tokens.contains(HealthToken.gluten.rawValue) || tokens.contains(HealthToken.wheat.rawValue) {
                score -= 18
                warnings.append(EvaluationReason(kind: .glutenSensitivity))
            }

            if profile.sugarTracking,
               case let .food(nutrition) = product.details,
               let sugar = nutrition.sugar,
               sugar >= 10 {
                score -= min(22, sugar)
                warnings.append(EvaluationReason(kind: .sugarTracking, numericValue: sugar))
            }
        }

        score = min(100, max(0, score))

        let verdict: EvaluationVerdict
        switch score {
        case 75...100:
            verdict = .good
        case 45..<75:
            verdict = .caution
        default:
            verdict = .avoid
        }

        let alternatives: [EvaluatedAlternative]
        if includeAlternatives {
            alternatives = product.alternativeSuggestions.compactMap { suggestion in
                guard let alternative = self.product(for: suggestion.productBarcode) else { return nil }
                let alternativeScore = evaluate(product: alternative, profile: profile, includeAlternatives: false).personalizedScore
                return EvaluatedAlternative(product: alternative, reasonKey: suggestion.reasonKey, score: alternativeScore)
            }
            .sorted { $0.score > $1.score }
        } else {
            alternatives = []
        }

        return ProductEvaluation(
            product: product,
            personalizedScore: score,
            verdict: verdict,
            warnings: warnings,
            positives: product.highlightKeys,
            alternatives: alternatives
        )
    }

    private static func makeProducts() -> [Product] {
        [
            Product(
                barcode: "460200000001",
                nameKey: "product.flakes.kosmostars.name",
                imageName: "products.flakes.kosmostars",
                category: .food,
                kind: .flakes,
                genericScore: 74,
                descriptionKey: "product.flakes.kosmostars.description",
                highlightKeys: ["highlight.kidsFavorite"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.addedSugar.rawValue, HealthToken.honey.rawValue, HealthToken.colorants.rawValue],
                details: .food(NutritionFacts(calories: 392, proteins: 6.1, fats: 4.8, carbohydrates: 79.0, sugar: 26)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000004", reasonKey: "alternative.betterSugar"),
                    AlternativeSuggestion(productBarcode: "460200000002", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000002",
                nameKey: "product.flakes.khrutka.name",
                imageName: "products.flakes.khrutka",
                category: .food,
                kind: .flakes,
                genericScore: 91,
                descriptionKey: "product.flakes.khrutka.description",
                highlightKeys: ["highlight.wholeGrains"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.cocoa.rawValue, HealthToken.addedSugar.rawValue],
                details: .food(NutritionFacts(calories: 365, proteins: 7.0, fats: 5.4, carbohydrates: 70.0, sugar: 18)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000004", reasonKey: "alternative.lowerCalories"),
                    AlternativeSuggestion(productBarcode: "460200000003", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000003",
                nameKey: "product.flakes.oreo.name",
                imageName: "products.flakes.oreo",
                category: .food,
                kind: .flakes,
                genericScore: 67,
                descriptionKey: "product.flakes.oreo.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.cocoa.rawValue, HealthToken.addedSugar.rawValue, HealthToken.palmOil.rawValue],
                details: .food(NutritionFacts(calories: 405, proteins: 5.2, fats: 7.8, carbohydrates: 78.0, sugar: 28)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000004", reasonKey: "alternative.betterComposition"),
                    AlternativeSuggestion(productBarcode: "460200000002", reasonKey: "alternative.betterSugar")
                ]
            ),
            Product(
                barcode: "460200000004",
                nameKey: "product.flakes.redprice.name",
                imageName: "products.flakes.redprice",
                category: .food,
                kind: .flakes,
                genericScore: 46,
                descriptionKey: "product.flakes.redprice.description",
                highlightKeys: ["highlight.lowerSugar", "highlight.simpleComposition"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.oatFlour.rawValue],
                details: .food(NutritionFacts(calories: 344, proteins: 8.0, fats: 2.1, carbohydrates: 72.0, sugar: 7)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000008", reasonKey: "alternative.betterProtein"),
                    AlternativeSuggestion(productBarcode: "460200000006", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000005",
                nameKey: "product.yogurt.frugurt.name",
                imageName: "products.yogurt.frugurt",
                category: .food,
                kind: .yogurt,
                genericScore: 61,
                descriptionKey: "product.yogurt.frugurt.description",
                highlightKeys: ["highlight.liveCultures"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue, HealthToken.strawberries.rawValue, HealthToken.probiotics.rawValue],
                details: .food(NutritionFacts(calories: 124, proteins: 3.4, fats: 2.8, carbohydrates: 20.0, sugar: 15)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000006", reasonKey: "alternative.betterProtein"),
                    AlternativeSuggestion(productBarcode: "460200000008", reasonKey: "alternative.betterSugar")
                ]
            ),
            Product(
                barcode: "460200000006",
                nameKey: "product.yogurt.teos.name",
                imageName: "products.yogurt.teos",
                category: .food,
                kind: .yogurt,
                genericScore: 88,
                descriptionKey: "product.yogurt.teos.description",
                highlightKeys: ["highlight.highProtein", "highlight.cleanerComposition"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.probiotics.rawValue],
                details: .food(NutritionFacts(calories: 78, proteins: 10.0, fats: 2.0, carbohydrates: 4.2, sugar: 3)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000008", reasonKey: "alternative.betterProtein"),
                    AlternativeSuggestion(productBarcode: "460200000007", reasonKey: "alternative.lowerCalories")
                ]
            ),
            Product(
                barcode: "460200000007",
                nameKey: "product.yogurt.savushkin.name",
                imageName: "products.yogurt.savushkin",
                category: .food,
                kind: .yogurt,
                genericScore: 69,
                descriptionKey: "product.yogurt.savushkin.description",
                highlightKeys: ["highlight.lightTexture"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue, HealthToken.strawberries.rawValue],
                details: .food(NutritionFacts(calories: 109, proteins: 4.1, fats: 2.5, carbohydrates: 16.0, sugar: 12)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000008", reasonKey: "alternative.betterSugar"),
                    AlternativeSuggestion(productBarcode: "460200000006", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000008",
                nameKey: "product.yogurt.activia.name",
                imageName: "products.yogurt.activia",
                category: .food,
                kind: .yogurt,
                genericScore: 82,
                descriptionKey: "product.yogurt.activia.description",
                highlightKeys: ["highlight.probioticSupport", "highlight.lowerSugar"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.probiotics.rawValue],
                details: .food(NutritionFacts(calories: 92, proteins: 5.0, fats: 2.4, carbohydrates: 10.0, sugar: 6)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000006", reasonKey: "alternative.betterProtein"),
                    AlternativeSuggestion(productBarcode: "460200000007", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000009",
                nameKey: "product.cream.spf30.name",
                imageName: "products.cream.spf30",
                category: .cosmetics,
                kind: .cream,
                genericScore: 58,
                descriptionKey: "product.cream.spf30.description",
                highlightKeys: ["highlight.cityComfort"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.alcohol.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.spf30.type",
                    audienceKey: "detail.city.audience",
                    purposeKey: "detail.spf30.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000010", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000012", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460200000010",
                nameKey: "product.cream.spf40.name",
                imageName: "products.cream.spf40",
                category: .cosmetics,
                kind: .cream,
                genericScore: 86,
                descriptionKey: "product.cream.spf40.description",
                highlightKeys: ["highlight.mineralFilter", "highlight.sensitiveSkin"],
                sensitivityTokens: [HealthToken.zincOxide.rawValue, HealthToken.niacinamide.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.spf40.type",
                    audienceKey: "detail.sensitive.audience",
                    purposeKey: "detail.spf40.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000012", reasonKey: "alternative.betterComposition"),
                    AlternativeSuggestion(productBarcode: "460200000011", reasonKey: "alternative.lowerIrritation")
                ]
            ),
            Product(
                barcode: "460200000011",
                nameKey: "product.cream.spf50.name",
                imageName: "products.cream.spf50",
                category: .cosmetics,
                kind: .cream,
                genericScore: 74,
                descriptionKey: "product.cream.spf50.description",
                highlightKeys: ["highlight.sportReady"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.dimethicone.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.spf50.type",
                    audienceKey: "detail.outdoor.audience",
                    purposeKey: "detail.spf50.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000012", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000010", reasonKey: "alternative.lowerIrritation")
                ]
            ),
            Product(
                barcode: "460200000012",
                nameKey: "product.cream.spf50v2.name",
                imageName: "products.cream.spf50v2",
                category: .cosmetics,
                kind: .cream,
                genericScore: 91,
                descriptionKey: "product.cream.spf50v2.description",
                highlightKeys: ["highlight.familyFriendly", "highlight.cleanerComposition"],
                sensitivityTokens: [HealthToken.zincOxide.rawValue, HealthToken.panthenol.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.spf50kids.type",
                    audienceKey: "detail.kids.audience",
                    purposeKey: "detail.spf50kids.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000010", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460200000011", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000013",
                nameKey: "product.shampoo.bubchen.name",
                imageName: "products.shampoo.bubchen",
                category: .cosmetics,
                kind: .shampoo,
                genericScore: 83,
                descriptionKey: "product.shampoo.bubchen.description",
                highlightKeys: ["highlight.kidsFriendly", "highlight.gentleCleanse"],
                sensitivityTokens: [HealthToken.aloe.rawValue, HealthToken.panthenol.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.shampoo.kids.type",
                    audienceKey: "detail.kids.audience",
                    purposeKey: "detail.shampoo.kids.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000016", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460200000014", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000014",
                nameKey: "product.shampoo.head.name",
                imageName: "products.shampoo.head",
                category: .cosmetics,
                kind: .shampoo,
                genericScore: 54,
                descriptionKey: "product.shampoo.head.description",
                highlightKeys: ["highlight.antiDandruff"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.sulfates.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.shampoo.scalp.type",
                    audienceKey: "detail.scalp.audience",
                    purposeKey: "detail.shampoo.scalp.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000016", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460200000015", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000015",
                nameKey: "product.shampoo.jojo.name",
                imageName: "products.shampoo.jojo",
                category: .cosmetics,
                kind: .shampoo,
                genericScore: 67,
                descriptionKey: "product.shampoo.jojo.description",
                highlightKeys: ["highlight.repairCare"],
                sensitivityTokens: [HealthToken.silicones.rawValue, HealthToken.fragrance.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.shampoo.repair.type",
                    audienceKey: "detail.dryhair.audience",
                    purposeKey: "detail.shampoo.repair.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000016", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000013", reasonKey: "alternative.lowerIrritation")
                ]
            ),
            Product(
                barcode: "460200000016",
                nameKey: "product.shampoo.vois.name",
                imageName: "products.shampoo.vois",
                category: .cosmetics,
                kind: .shampoo,
                genericScore: 88,
                descriptionKey: "product.shampoo.vois.description",
                highlightKeys: ["highlight.sulfateFree", "highlight.cleanerComposition"],
                sensitivityTokens: [HealthToken.aloe.rawValue, HealthToken.panthenol.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.shampoo.daily.type",
                    audienceKey: "detail.everyday.audience",
                    purposeKey: "detail.shampoo.daily.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000013", reasonKey: "alternative.gentlerUse"),
                    AlternativeSuggestion(productBarcode: "460200000015", reasonKey: "alternative.lowerIrritation")
                ]
            ),
            Product(
                barcode: "460200000017",
                nameKey: "product.washing.ariel.name",
                imageName: "products.washing.ariel",
                category: .household,
                kind: .washing,
                genericScore: 64,
                descriptionKey: "product.washing.ariel.description",
                highlightKeys: ["highlight.deepClean", "highlight.quickDissolve"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.colorants.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.washing.capsules.type",
                    audienceKey: "detail.washing.family.audience",
                    purposeKey: "detail.washing.ariel.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000019", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000020", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460200000018",
                nameKey: "product.washing.bimax.name",
                imageName: "products.washing.bimax",
                category: .household,
                kind: .washing,
                genericScore: 49,
                descriptionKey: "product.washing.bimax.description",
                highlightKeys: ["highlight.colorProtection"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.colorants.rawValue, HealthToken.essentialOils.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.washing.capsules.type",
                    audienceKey: "detail.washing.color.audience",
                    purposeKey: "detail.washing.bimax.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000019", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460200000017", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000019",
                nameKey: "product.washing.lamm.name",
                imageName: "products.washing.lamm",
                category: .household,
                kind: .washing,
                genericScore: 85,
                descriptionKey: "product.washing.lamm.description",
                highlightKeys: ["highlight.hypoallergenicLaundry", "highlight.cleanerComposition"],
                sensitivityTokens: [HealthToken.essentialOils.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.washing.sensitive.type",
                    audienceKey: "detail.washing.sensitive.audience",
                    purposeKey: "detail.washing.lamm.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000020", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000017", reasonKey: "alternative.lowerIrritation")
                ]
            ),
            Product(
                barcode: "460200000020",
                nameKey: "product.washing.losk.name",
                imageName: "products.washing.losk",
                category: .household,
                kind: .washing,
                genericScore: 68,
                descriptionKey: "product.washing.losk.description",
                highlightKeys: ["highlight.deepClean", "highlight.colorProtection"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.alcohol.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.washing.capsules.type",
                    audienceKey: "detail.washing.everyday.audience",
                    purposeKey: "detail.washing.losk.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000019", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000017", reasonKey: "alternative.betterComposition")
                ]
            ),

            // --- Expanded catalog: food snacks & dairy ---
            Product(
                barcode: "460200000021",
                nameKey: "product.snack.lays.name",
                imageName: "products.flakes.kosmostars",
                category: .food,
                kind: .snack,
                genericScore: 42,
                descriptionKey: "product.snack.lays.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.addedSugar.rawValue, HealthToken.palmOil.rawValue, HealthToken.colorants.rawValue],
                details: .food(NutritionFacts(calories: 536, proteins: 6.5, fats: 33.0, carbohydrates: 52.0, sugar: 1)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000025", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000004", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460200000022",
                nameKey: "product.snack.milka.name",
                imageName: "products.flakes.oreo",
                category: .food,
                kind: .snack,
                genericScore: 51,
                descriptionKey: "product.snack.milka.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue, HealthToken.cocoa.rawValue, HealthToken.palmOil.rawValue],
                details: .food(NutritionFacts(calories: 535, proteins: 7.5, fats: 30.0, carbohydrates: 58.0, sugar: 55)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000002", reasonKey: "alternative.betterSugar"),
                    AlternativeSuggestion(productBarcode: "460200000006", reasonKey: "alternative.betterProtein")
                ]
            ),
            Product(
                barcode: "460200000023",
                nameKey: "product.dairy.biomax.name",
                imageName: "products.yogurt.teos",
                category: .food,
                kind: .dairy,
                genericScore: 78,
                descriptionKey: "product.dairy.biomax.description",
                highlightKeys: ["highlight.liveCultures", "highlight.highProtein"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.probiotics.rawValue],
                details: .food(NutritionFacts(calories: 56, proteins: 4.8, fats: 1.5, carbohydrates: 5.5, sugar: 5)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000006", reasonKey: "alternative.betterProtein"),
                    AlternativeSuggestion(productBarcode: "460200000008", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000024",
                nameKey: "product.dairy.prostokvashino.name",
                imageName: "products.yogurt.savushkin",
                category: .food,
                kind: .dairy,
                genericScore: 71,
                descriptionKey: "product.dairy.prostokvashino.description",
                highlightKeys: ["highlight.lightTexture", "highlight.simpleComposition"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue],
                details: .food(NutritionFacts(calories: 148, proteins: 2.8, fats: 10.0, carbohydrates: 3.2, sugar: 3)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000006", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000008", reasonKey: "alternative.betterSugar")
                ]
            ),
            Product(
                barcode: "460200000025",
                nameKey: "product.bread.donskoy.name",
                imageName: "products.flakes.redprice",
                category: .food,
                kind: .snack,
                genericScore: 83,
                descriptionKey: "product.bread.donskoy.description",
                highlightKeys: ["highlight.wholeGrains", "highlight.simpleComposition"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.wheat.rawValue],
                details: .food(NutritionFacts(calories: 212, proteins: 7.5, fats: 1.2, carbohydrates: 42.0, sugar: 3)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000004", reasonKey: "alternative.lowerCalories"),
                    AlternativeSuggestion(productBarcode: "460200000002", reasonKey: "alternative.betterProtein")
                ]
            ),
            Product(
                barcode: "460200000026",
                nameKey: "product.snack.pringles.name",
                imageName: "products.flakes.kosmostars",
                category: .food,
                kind: .snack,
                genericScore: 38,
                descriptionKey: "product.snack.pringles.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.addedSugar.rawValue, HealthToken.palmOil.rawValue, HealthToken.colorants.rawValue, HealthToken.wheat.rawValue],
                details: .food(NutritionFacts(calories: 524, proteins: 5.5, fats: 34.0, carbohydrates: 51.0, sugar: 2)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000025", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000021", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460200000027",
                nameKey: "product.snack.twix.name",
                imageName: "products.flakes.oreo",
                category: .food,
                kind: .snack,
                genericScore: 31,
                descriptionKey: "product.snack.twix.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue, HealthToken.palmOil.rawValue, HealthToken.wheat.rawValue, HealthToken.cocoa.rawValue],
                details: .food(NutritionFacts(calories: 498, proteins: 4.5, fats: 23.0, carbohydrates: 66.0, sugar: 47)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000022", reasonKey: "alternative.betterSugar"),
                    AlternativeSuggestion(productBarcode: "460200000008", reasonKey: "alternative.betterProtein")
                ]
            ),
            Product(
                barcode: "460200000028",
                nameKey: "product.snack.kinder.name",
                imageName: "products.flakes.kosmostars",
                category: .food,
                kind: .snack,
                genericScore: 29,
                descriptionKey: "product.snack.kinder.description",
                highlightKeys: ["highlight.kidsFavorite"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue, HealthToken.cocoa.rawValue, HealthToken.honey.rawValue],
                details: .food(NutritionFacts(calories: 545, proteins: 8.5, fats: 31.0, carbohydrates: 59.0, sugar: 55)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000022", reasonKey: "alternative.betterSugar"),
                    AlternativeSuggestion(productBarcode: "460200000001", reasonKey: "alternative.betterComposition")
                ]
            ),

            // --- Expanded catalog: cosmetics ---
            Product(
                barcode: "460200000029",
                nameKey: "product.lotion.garnier.name",
                imageName: "products.cream.spf40",
                category: .cosmetics,
                kind: .soap,
                genericScore: 65,
                descriptionKey: "product.lotion.garnier.description",
                highlightKeys: ["highlight.sensitiveSkin", "highlight.lightTexture"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.alcohol.rawValue, HealthToken.dimethicone.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.lotion.body.type",
                    audienceKey: "detail.everyday.audience",
                    purposeKey: "detail.lotion.garnier.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000012", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000010", reasonKey: "alternative.lowerIrritation")
                ]
            ),
            Product(
                barcode: "460200000030",
                nameKey: "product.toothpaste.colgate.name",
                imageName: "products.shampoo.vois",
                category: .cosmetics,
                kind: .soap,
                genericScore: 73,
                descriptionKey: "product.toothpaste.colgate.description",
                highlightKeys: ["highlight.antiDandruff", "highlight.deepClean"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.sulfates.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.toothpaste.type",
                    audienceKey: "detail.everyday.audience",
                    purposeKey: "detail.toothpaste.colgate.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000016", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460200000013", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000031",
                nameKey: "product.deodorant.rexona.name",
                imageName: "products.cream.spf30",
                category: .cosmetics,
                kind: .soap,
                genericScore: 58,
                descriptionKey: "product.deodorant.rexona.description",
                highlightKeys: ["highlight.sportReady"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.alcohol.rawValue, HealthToken.dimethicone.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.deodorant.type",
                    audienceKey: "detail.outdoor.audience",
                    purposeKey: "detail.deodorant.rexona.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000029", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460200000012", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460200000032",
                nameKey: "product.bodywash.nivea.name",
                imageName: "products.shampoo.bubchen",
                category: .cosmetics,
                kind: .soap,
                genericScore: 76,
                descriptionKey: "product.bodywash.nivea.description",
                highlightKeys: ["highlight.gentleCleanse", "highlight.sensitiveSkin"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.panthenol.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.bodywash.type",
                    audienceKey: "detail.sensitive.audience",
                    purposeKey: "detail.bodywash.nivea.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000016", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000013", reasonKey: "alternative.lowerIrritation")
                ]
            ),

            // --- Expanded catalog: household ---
            Product(
                barcode: "460200000033",
                nameKey: "product.dishsoap.fairy.name",
                imageName: "products.washing.ariel",
                category: .household,
                kind: .washing,
                genericScore: 61,
                descriptionKey: "product.dishsoap.fairy.description",
                highlightKeys: ["highlight.deepClean", "highlight.quickDissolve"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.sulfates.rawValue, HealthToken.colorants.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.dishsoap.type",
                    audienceKey: "detail.washing.family.audience",
                    purposeKey: "detail.dishsoap.fairy.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000035", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000019", reasonKey: "alternative.lowerIrritation")
                ]
            ),
            Product(
                barcode: "460200000034",
                nameKey: "product.cleaner.mrproper.name",
                imageName: "products.washing.bimax",
                category: .household,
                kind: .washing,
                genericScore: 55,
                descriptionKey: "product.cleaner.mrproper.description",
                highlightKeys: ["highlight.deepClean"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.colorants.rawValue, HealthToken.alcohol.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.cleaner.type",
                    audienceKey: "detail.washing.color.audience",
                    purposeKey: "detail.cleaner.mrproper.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000035", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460200000019", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460200000035",
                nameKey: "product.cleaner.frosch.name",
                imageName: "products.washing.lamm",
                category: .household,
                kind: .washing,
                genericScore: 88,
                descriptionKey: "product.cleaner.frosch.description",
                highlightKeys: ["highlight.hypoallergenicLaundry", "highlight.cleanerComposition"],
                sensitivityTokens: [HealthToken.essentialOils.rawValue],
                details: .care(ProductCareDetails(
                    typeKey: "detail.cleaner.eco.type",
                    audienceKey: "detail.washing.sensitive.audience",
                    purposeKey: "detail.cleaner.frosch.purpose"
                )),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460200000019", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460200000033", reasonKey: "alternative.betterComposition")
                ]
            )
        ]
    }
}
