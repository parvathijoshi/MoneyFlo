import Foundation

enum CurrencyCode: String, Codable, CaseIterable, Identifiable, Sendable {
    case INR
    case CAD
    case EUR

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .INR: return "₹"
        case .CAD: return "$"
        case .EUR: return "€"
        }
    }

    var displayName: String {
        switch self {
        case .INR: return "Indian Rupee"
        case .CAD: return "Canadian Dollar"
        case .EUR: return "Euro"
        }
    }
}

enum AccountType: String, Codable, CaseIterable, Identifiable, Sendable {
    case checking
    case savings
    case cash
    case creditCard

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .checking: return "Checking"
        case .savings: return "Savings"
        case .cash: return "Cash"
        case .creditCard: return "Credit Card"
        }
    }

    var systemImage: String {
        switch self {
        case .checking: return "building.columns"
        case .savings: return "banknote"
        case .cash: return "wallet.pass"
        case .creditCard: return "creditcard"
        }
    }
}

enum EntryType: String, Codable, CaseIterable, Identifiable, Sendable {
    case income
    case expense

    var id: String { rawValue }
    var displayName: String { self == .income ? "Income" : "Expense" }
}

enum RateSource: String, Codable, Sendable {
    case automatic
    case manual
}

enum GoalStatus: String, Codable, Sendable {
    case active
    case achieved
    case overdue
    case completed
}

enum LoanStatus: String, Codable, Sendable {
    case active
    case paidOff
}

enum ProfileScope: String, Codable, CaseIterable, Identifiable, Sendable {
    case me
    case partner
    case household

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .me: return "Me"
        case .partner: return "Partner"
        case .household: return "Household"
        }
    }
}
