import Foundation

struct UserProfile: Identifiable, Hashable {
    let id: UUID
    var name: String
    var relation: ProfileRelation
    var allergies: [HealthPreference]
    var intolerances: [HealthPreference]
    var avoidIngredients: [HealthPreference]
    var glutenSensitivity: Bool
    var sugarTracking: Bool
    var scanHistory: [ScanRecord]
    var favouriteProductBarcodes: Set<String>

    init(
        id: UUID = UUID(),
        name: String,
        relation: ProfileRelation,
        allergies: [HealthPreference] = [],
        intolerances: [HealthPreference] = [],
        avoidIngredients: [HealthPreference] = [],
        glutenSensitivity: Bool = false,
        sugarTracking: Bool = false,
        scanHistory: [ScanRecord] = [],
        favouriteProductBarcodes: Set<String> = []
    ) {
        self.id = id
        self.name = name
        self.relation = relation
        self.allergies = allergies
        self.intolerances = intolerances
        self.avoidIngredients = avoidIngredients
        self.glutenSensitivity = glutenSensitivity
        self.sugarTracking = sugarTracking
        self.scanHistory = scanHistory
        self.favouriteProductBarcodes = favouriteProductBarcodes
    }
}

enum ProfileRelation: String, CaseIterable, Identifiable {
    case primary
    case child
    case partner

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .primary: return "profile.relation.primary"
        case .child: return "profile.relation.child"
        case .partner: return "profile.relation.partner"
        }
    }
}
