import Foundation

final class MockProductService {
    private(set) var allProducts: [Product]

    var qrCarts: [QRCart] {
        [
            QRCart(nameKey: "qr.cart.vkusvill",
                   productBarcodes: ["460300000005", "460300000014", "460300000011", "460300000026"]),
            QRCart(nameKey: "qr.cart.lavka",
                   productBarcodes: ["460300000007", "460300000003", "460300000019", "460300000027"]),
            QRCart(nameKey: "qr.cart.sports",
                   productBarcodes: ["460300000013", "460300000010", "460300000016", "460300000025"]),
            QRCart(nameKey: "qr.cart.family",
                   productBarcodes: ["460300000001", "460300000006", "460300000022", "460300000020", "460300000027"])
        ]
    }

    var hypeProducts: [Product] {
        allProducts.filter { $0.kind == .hype }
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
            imageName: "products.pasta.barilla",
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

    func search(query: String) -> [Product] {
        let candidates = allProducts.filter { $0.kind != .manual }
        guard !query.isEmpty else { return candidates }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return candidates.filter { product in
            let enName = LocalizationService.string(product.nameKey, language: .english)
            let ruName = LocalizationService.string(product.nameKey, language: .russian)
            return enName.localizedCaseInsensitiveContains(q)
                || ruName.localizedCaseInsensitiveContains(q)
                || product.barcode.contains(q)
        }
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
        case 75...100: verdict = .good
        case 45..<75:  verdict = .caution
        default:       verdict = .avoid
        }

        let alternatives: [EvaluatedAlternative]
        if includeAlternatives {
            alternatives = product.alternativeSuggestions.compactMap { suggestion in
                guard let alternative = self.product(for: suggestion.productBarcode) else { return nil }
                let altScore = evaluate(product: alternative, profile: profile, includeAlternatives: false).personalizedScore
                return EvaluatedAlternative(product: alternative, reasonKey: suggestion.reasonKey, score: altScore)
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

    // MARK: - Product catalogue

    private static func makeProducts() -> [Product] {
        var all: [Product] = []

        // MARK: Chocolate bars
        all += [
            Product(
                barcode: "460300000001",
                nameKey: "product.bar.kitkat.name",
                imageName: "products.bar.kitkat",
                category: .food, kind: .bar, genericScore: 84,
                descriptionKey: "product.bar.kitkat.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue, HealthToken.cocoa.rawValue, HealthToken.wheat.rawValue, HealthToken.palmOil.rawValue],
                details: .food(NutritionFacts(calories: 499, proteins: 6.3, fats: 24.4, carbohydrates: 65.0, sugar: 50)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000002", reasonKey: "alternative.betterSugar"),
                    AlternativeSuggestion(productBarcode: "460300000003", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460300000002",
                nameKey: "product.bar.step.name",
                imageName: "products.bar.step",
                category: .food, kind: .bar, genericScore: 45,
                descriptionKey: "product.bar.step.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue, HealthToken.cocoa.rawValue, HealthToken.palmOil.rawValue],
                details: .food(NutritionFacts(calories: 515, proteins: 8.1, fats: 29.5, carbohydrates: 59.0, sugar: 51)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000001", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460300000003", reasonKey: "alternative.betterSugar")
                ]
            ),
            Product(
                barcode: "460300000003",
                nameKey: "product.bar.mars.name",
                imageName: "products.bar.mars",
                category: .food, kind: .bar, genericScore: 67,
                descriptionKey: "product.bar.mars.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue, HealthToken.cocoa.rawValue],
                details: .food(NutritionFacts(calories: 449, proteins: 4.2, fats: 17.4, carbohydrates: 68.5, sugar: 59)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000002", reasonKey: "alternative.betterSugar"),
                    AlternativeSuggestion(productBarcode: "460300000001", reasonKey: "alternative.cleanerIngredients")
                ]
            )
        ]

        // MARK: Caesar salads
        all += [
            Product(
                barcode: "460300000004",
                nameKey: "product.caesar.yandex.name",
                imageName: "products.caesar.yandex",
                category: .food, kind: .caesar, genericScore: 91,
                descriptionKey: "product.caesar.yandex.description",
                highlightKeys: ["highlight.highProtein", "highlight.lightTexture"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue],
                details: .food(NutritionFacts(calories: 145, proteins: 9.8, fats: 10.5, carbohydrates: 3.2, sugar: 2)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000005", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460300000006", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460300000005",
                nameKey: "product.caesar.samokat.name",
                imageName: "products.caesar.samokat",
                category: .food, kind: .caesar, genericScore: 77,
                descriptionKey: "product.caesar.samokat.description",
                highlightKeys: ["highlight.highProtein", "highlight.cleanerComposition"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.lactose.rawValue],
                details: .food(NutritionFacts(calories: 138, proteins: 11.2, fats: 9.8, carbohydrates: 2.8, sugar: 1)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000004", reasonKey: "alternative.betterProtein"),
                    AlternativeSuggestion(productBarcode: "460300000006", reasonKey: "alternative.lowerCalories")
                ]
            ),
            Product(
                barcode: "460300000006",
                nameKey: "product.caesar.magnit.name",
                imageName: "products.caesar.magnit",
                category: .food, kind: .caesar, genericScore: 75,
                descriptionKey: "product.caesar.magnit.description",
                highlightKeys: ["highlight.lightTexture"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue, HealthToken.colorants.rawValue],
                details: .food(NutritionFacts(calories: 158, proteins: 8.5, fats: 11.8, carbohydrates: 4.5, sugar: 3)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000005", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460300000004", reasonKey: "alternative.betterProtein")
                ]
            )
        ]

        // MARK: Chips
        all += [
            Product(
                barcode: "460300000007",
                nameKey: "product.chips.lays.name",
                imageName: "products.chips.lays",
                category: .food, kind: .chips, genericScore: 61,
                descriptionKey: "product.chips.lays.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.palmOil.rawValue, HealthToken.addedSugar.rawValue, HealthToken.colorants.rawValue],
                details: .food(NutritionFacts(calories: 536, proteins: 6.5, fats: 33.0, carbohydrates: 52.0, sugar: 1)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000008", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460300000009", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460300000008",
                nameKey: "product.chips.potato.name",
                imageName: "products.chips.potato",
                category: .food, kind: .chips, genericScore: 48,
                descriptionKey: "product.chips.potato.description",
                highlightKeys: ["highlight.simpleComposition"],
                sensitivityTokens: [HealthToken.addedSugar.rawValue, HealthToken.palmOil.rawValue],
                details: .food(NutritionFacts(calories: 498, proteins: 5.8, fats: 28.0, carbohydrates: 56.0, sugar: 1)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000007", reasonKey: "alternative.betterSugar"),
                    AlternativeSuggestion(productBarcode: "460300000009", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460300000009",
                nameKey: "product.chips.pringles.name",
                imageName: "products.chips.pringles",
                category: .food, kind: .chips, genericScore: 65,
                descriptionKey: "product.chips.pringles.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.wheat.rawValue, HealthToken.addedSugar.rawValue, HealthToken.palmOil.rawValue, HealthToken.colorants.rawValue],
                details: .food(NutritionFacts(calories: 524, proteins: 5.5, fats: 34.0, carbohydrates: 51.0, sugar: 2)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000008", reasonKey: "alternative.betterComposition"),
                    AlternativeSuggestion(productBarcode: "460300000007", reasonKey: "alternative.cleanerIngredients")
                ]
            )
        ]

        // MARK: Ham
        all += [
            Product(
                barcode: "460300000010",
                nameKey: "product.ham.cherkizovo.name",
                imageName: "products.ham.cherkizovo",
                category: .food, kind: .ham, genericScore: 84,
                descriptionKey: "product.ham.cherkizovo.description",
                highlightKeys: ["highlight.highProtein"],
                sensitivityTokens: [HealthToken.addedSugar.rawValue, HealthToken.colorants.rawValue],
                details: .food(NutritionFacts(calories: 144, proteins: 15.2, fats: 8.8, carbohydrates: 1.2, sugar: 1)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000011", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460300000012", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460300000011",
                nameKey: "product.ham.imperium.name",
                imageName: "products.ham.imperium_taste",
                category: .food, kind: .ham, genericScore: 78,
                descriptionKey: "product.ham.imperium.description",
                highlightKeys: ["highlight.highProtein", "highlight.cleanerComposition"],
                sensitivityTokens: [HealthToken.addedSugar.rawValue],
                details: .food(NutritionFacts(calories: 128, proteins: 16.8, fats: 6.5, carbohydrates: 0.8, sugar: 0)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000010", reasonKey: "alternative.betterProtein"),
                    AlternativeSuggestion(productBarcode: "460300000012", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460300000012",
                nameKey: "product.ham.remit.name",
                imageName: "products.ham.remit",
                category: .food, kind: .ham, genericScore: 95,
                descriptionKey: "product.ham.remit.description",
                highlightKeys: ["highlight.highProtein"],
                sensitivityTokens: [HealthToken.addedSugar.rawValue, HealthToken.colorants.rawValue],
                details: .food(NutritionFacts(calories: 135, proteins: 14.9, fats: 7.9, carbohydrates: 1.5, sugar: 1)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000011", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460300000010", reasonKey: "alternative.betterProtein")
                ]
            )
        ]

        // MARK: Pasta
        all += [
            Product(
                barcode: "460300000013",
                nameKey: "product.pasta.barilla.name",
                imageName: "products.pasta.barilla",
                category: .food, kind: .pasta, genericScore: 85,
                descriptionKey: "product.pasta.barilla.description",
                highlightKeys: ["highlight.highProtein", "highlight.simpleComposition"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.wheat.rawValue],
                details: .food(NutritionFacts(calories: 353, proteins: 12.4, fats: 1.5, carbohydrates: 71.4, sugar: 3)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000014", reasonKey: "alternative.lowerCalories"),
                    AlternativeSuggestion(productBarcode: "460300000015", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460300000014",
                nameKey: "product.pasta.baisad.name",
                imageName: "products.pasta.baisad",
                category: .food, kind: .pasta, genericScore: 78,
                descriptionKey: "product.pasta.baisad.description",
                highlightKeys: ["highlight.simpleComposition"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.wheat.rawValue],
                details: .food(NutritionFacts(calories: 344, proteins: 11.8, fats: 1.2, carbohydrates: 72.0, sugar: 2)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000013", reasonKey: "alternative.betterProtein"),
                    AlternativeSuggestion(productBarcode: "460300000015", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460300000015",
                nameKey: "product.pasta.pasteroni.name",
                imageName: "products.pasta.pasteroni",
                category: .food, kind: .pasta, genericScore: 94,
                descriptionKey: "product.pasta.pasteroni.description",
                highlightKeys: ["highlight.simpleComposition"],
                sensitivityTokens: [HealthToken.gluten.rawValue, HealthToken.wheat.rawValue, HealthToken.addedSugar.rawValue],
                details: .food(NutritionFacts(calories: 356, proteins: 10.5, fats: 1.8, carbohydrates: 73.5, sugar: 3)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000013", reasonKey: "alternative.betterProtein"),
                    AlternativeSuggestion(productBarcode: "460300000014", reasonKey: "alternative.cleanerIngredients")
                ]
            )
        ]

        // MARK: Antiperspirant
        all += [
            Product(
                barcode: "460300000016",
                nameKey: "product.antiperspirant.garnier.name",
                imageName: "products.antiperspirant.garnier",
                category: .cosmetics, kind: .antiperspirant, genericScore: 83,
                descriptionKey: "product.antiperspirant.garnier.description",
                highlightKeys: ["highlight.sportReady"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.alcohol.rawValue, HealthToken.dimethicone.rawValue],
                details: .care(ProductCareDetails(typeKey: "detail.antiperspirant.type", audienceKey: "detail.outdoor.audience", purposeKey: "detail.antiperspirant.garnier.purpose")),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000017", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460300000018", reasonKey: "alternative.cleanerIngredients")
                ]
            ),
            Product(
                barcode: "460300000017",
                nameKey: "product.antiperspirant.dry.name",
                imageName: "products.antiperspirant.dry",
                category: .cosmetics, kind: .antiperspirant, genericScore: 98,
                descriptionKey: "product.antiperspirant.dry.description",
                highlightKeys: ["highlight.sportReady", "highlight.lightTexture"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.alcohol.rawValue],
                details: .care(ProductCareDetails(typeKey: "detail.antiperspirant.type", audienceKey: "detail.outdoor.audience", purposeKey: "detail.antiperspirant.dry.purpose")),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000018", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460300000016", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460300000018",
                nameKey: "product.antiperspirant.deonica.name",
                imageName: "products.antiperspirant.deonica",
                category: .cosmetics, kind: .antiperspirant, genericScore: 55,
                descriptionKey: "product.antiperspirant.deonica.description",
                highlightKeys: ["highlight.sensitiveSkin", "highlight.cleanerComposition"],
                sensitivityTokens: [HealthToken.fragrance.rawValue],
                details: .care(ProductCareDetails(typeKey: "detail.antiperspirant.type", audienceKey: "detail.sensitive.audience", purposeKey: "detail.antiperspirant.deonica.purpose")),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000017", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460300000016", reasonKey: "alternative.betterComposition")
                ]
            )
        ]

        // MARK: Toothpaste
        all += [
            Product(
                barcode: "460300000019",
                nameKey: "product.toothpaste.colgate.name",
                imageName: "products.toothpaste.colgate",
                category: .cosmetics, kind: .toothpaste, genericScore: 78,
                descriptionKey: "product.toothpaste.colgate.description",
                highlightKeys: ["highlight.antiDandruff", "highlight.deepClean"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.sulfates.rawValue],
                details: .care(ProductCareDetails(typeKey: "detail.toothpaste.type", audienceKey: "detail.everyday.audience", purposeKey: "detail.toothpaste.colgate.purpose")),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000020", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460300000021", reasonKey: "alternative.lowerIrritation")
                ]
            ),
            Product(
                barcode: "460300000020",
                nameKey: "product.toothpaste.dragon.name",
                imageName: "products.toothpaste.dragon",
                category: .cosmetics, kind: .toothpaste, genericScore: 55,
                descriptionKey: "product.toothpaste.dragon.description",
                highlightKeys: ["highlight.cleanerComposition", "highlight.sensitiveSkin"],
                sensitivityTokens: [HealthToken.fragrance.rawValue],
                details: .care(ProductCareDetails(typeKey: "detail.toothpaste.type", audienceKey: "detail.sensitive.audience", purposeKey: "detail.toothpaste.dragon.purpose")),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000021", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460300000019", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460300000021",
                nameKey: "product.toothpaste.marvis.name",
                imageName: "products.toothpaste.marvis",
                category: .cosmetics, kind: .toothpaste, genericScore: 93,
                descriptionKey: "product.toothpaste.marvis.description",
                highlightKeys: ["highlight.cleanerComposition", "highlight.sulfateFree"],
                sensitivityTokens: [HealthToken.essentialOils.rawValue],
                details: .care(ProductCareDetails(typeKey: "detail.toothpaste.type", audienceKey: "detail.everyday.audience", purposeKey: "detail.toothpaste.marvis.purpose")),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000020", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460300000019", reasonKey: "alternative.betterComposition")
                ]
            )
        ]

        // MARK: Dish soap
        all += [
            Product(
                barcode: "460300000022",
                nameKey: "product.dishsoap.fairy.name",
                imageName: "products.dishsoap.fairy",
                category: .household, kind: .dishSoap, genericScore: 98,
                descriptionKey: "product.dishsoap.fairy.description",
                highlightKeys: ["highlight.deepClean", "highlight.quickDissolve"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.sulfates.rawValue, HealthToken.colorants.rawValue],
                details: .care(ProductCareDetails(typeKey: "detail.dishsoap.type", audienceKey: "detail.washing.family.audience", purposeKey: "detail.dishsoap.fairy.purpose")),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000023", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460300000024", reasonKey: "alternative.lowerIrritation")
                ]
            ),
            Product(
                barcode: "460300000023",
                nameKey: "product.dishsoap.synergetic.name",
                imageName: "products.dishsoap.synergetic",
                category: .household, kind: .dishSoap, genericScore: 88,
                descriptionKey: "product.dishsoap.synergetic.description",
                highlightKeys: ["highlight.cleanerComposition", "highlight.hypoallergenicLaundry"],
                sensitivityTokens: [HealthToken.essentialOils.rawValue],
                details: .care(ProductCareDetails(typeKey: "detail.dishsoap.eco.type", audienceKey: "detail.washing.sensitive.audience", purposeKey: "detail.dishsoap.synergetic.purpose")),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000024", reasonKey: "alternative.lowerIrritation"),
                    AlternativeSuggestion(productBarcode: "460300000022", reasonKey: "alternative.betterComposition")
                ]
            ),
            Product(
                barcode: "460300000024",
                nameKey: "product.dishsoap.aos.name",
                imageName: "products.dishsoap.aos",
                category: .household, kind: .dishSoap, genericScore: 68,
                descriptionKey: "product.dishsoap.aos.description",
                highlightKeys: ["highlight.deepClean"],
                sensitivityTokens: [HealthToken.fragrance.rawValue, HealthToken.sulfates.rawValue],
                details: .care(ProductCareDetails(typeKey: "detail.dishsoap.type", audienceKey: "detail.washing.everyday.audience", purposeKey: "detail.dishsoap.aos.purpose")),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000023", reasonKey: "alternative.cleanerIngredients"),
                    AlternativeSuggestion(productBarcode: "460300000022", reasonKey: "alternative.betterComposition")
                ]
            )
        ]

        // MARK: Hype / trending
        all += [
            Product(
                barcode: "460300000025",
                nameKey: "product.hype.cocacola_y3000.name",
                imageName: "products.hype.coca-cola_y3000",
                category: .food, kind: .hype, genericScore: 70,
                descriptionKey: "product.hype.cocacola_y3000.description",
                highlightKeys: ["highlight.crispyTexture"],
                sensitivityTokens: [HealthToken.addedSugar.rawValue, HealthToken.colorants.rawValue],
                details: .food(NutritionFacts(calories: 43, proteins: 0, fats: 0, carbohydrates: 10.6, sugar: 10)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000026", reasonKey: "alternative.betterSugar")
                ]
            ),
            Product(
                barcode: "460300000026",
                nameKey: "product.hype.cottage_cheese.name",
                imageName: "products.hype.cottage_cheese",
                category: .food, kind: .hype, genericScore: 95,
                descriptionKey: "product.hype.cottage_cheese.description",
                highlightKeys: ["highlight.highProtein", "highlight.liveCultures"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue],
                details: .food(NutritionFacts(calories: 341, proteins: 8.5, fats: 23.0, carbohydrates: 24.0, sugar: 22)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000027", reasonKey: "alternative.betterSugar"),
                    AlternativeSuggestion(productBarcode: "460300000005", reasonKey: "alternative.betterProtein")
                ]
            ),
            Product(
                barcode: "460300000027",
                nameKey: "product.hype.icecream_67.name",
                imageName: "products.hype.icecream_67",
                category: .food, kind: .hype, genericScore: 67,
                descriptionKey: "product.hype.icecream_67.description",
                highlightKeys: ["highlight.liveCultures"],
                sensitivityTokens: [HealthToken.lactose.rawValue, HealthToken.addedSugar.rawValue],
                details: .food(NutritionFacts(calories: 287, proteins: 4.2, fats: 15.8, carbohydrates: 33.0, sugar: 29)),
                alternativeSuggestions: [
                    AlternativeSuggestion(productBarcode: "460300000026", reasonKey: "alternative.betterSugar"),
                    AlternativeSuggestion(productBarcode: "460300000005", reasonKey: "alternative.betterProtein")
                ]
            )
        ]

        return all
    }
}
