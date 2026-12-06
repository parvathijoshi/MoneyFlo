import Foundation

/// On-device, rule-based parsing for the private money chat. No financial text
/// or receipt image leaves the phone.
enum MoneyChatParser {
    private static let moneyWords = [
        "spent", "spend", "paid", "pay", "cost", "salary", "income", "earned",
        "earn", "total", "amount", "due", "bought", "buy", "for", "received",
        "got", "deposit"
    ]

    private static let incomeWords = [
        "salary", "paycheck", "pay day", "payday", "got paid", "income",
        "earned", "earn", "freelance", "bonus", "refund", "deposit", "received"
    ]

    private static let categoryKeywords: [(needle: String, words: [String])] = [
        ("grocer", ["grocer", "grocery", "supermarket", "costco", "food"]),
        ("rent", ["rent", "landlord"]),
        ("transport", ["transport", "gas", "fuel", "uber", "taxi", "transit", "parking", "car"]),
        ("dining", ["dining", "dinner", "lunch", "coffee", "restaurant", "cafe"]),
        ("utilities", ["utility", "hydro", "electric", "internet", "wifi", "phone bill"]),
        ("shopping", ["shopping", "clothes", "shoes", "amazon", "store"]),
        ("salary", ["salary", "paycheck", "payday", "pay day"]),
        ("freelance", ["freelance", "client", "invoice"])
    ]

    static func draft(
        text: String,
        categories: [Category],
        accounts: [Account],
        defaultAccountId: String?
    ) -> ChatTransactionDraft? {
        guard let amount = amountMinor(in: text) else { return nil }
        let normalized = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let type: EntryType = isIncome(normalized) ? .income : .expense
        guard let category = category(for: normalized, type: type, categories: categories) else {
            return nil
        }
        let account = account(defaultAccountId: defaultAccountId, accounts: accounts)
        return ChatTransactionDraft(
            type: type,
            amountMinor: amount,
            accountId: account?.id ?? "",
            categoryId: category.id,
            date: Date(),
            description: String(normalized.prefix(80))
        )
    }

    static func receiptDraft(
        ocrText: String,
        merchant: String?,
        totalMinor: Int?,
        date: Date?,
        categories: [Category],
        accounts: [Account],
        defaultAccountId: String?
    ) -> ChatTransactionDraft {
        let searchText = [merchant, ocrText].compactMap { $0 }.joined(separator: "\n")
        let amount = totalMinor ?? amountMinor(in: ocrText) ?? 0
        let category = category(for: searchText, type: .expense, categories: categories)
        let account = account(defaultAccountId: defaultAccountId, accounts: accounts)
        return ChatTransactionDraft(
            type: .expense,
            amountMinor: amount,
            accountId: account?.id ?? "",
            categoryId: category?.id ?? "",
            date: date ?? Date(),
            description: merchant?.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80).description
                ?? "Receipt"
        )
    }

    static func amountMinor(in text: String) -> Int? {
        let pattern = #"(?:CA\$|US\$|CAD|USD|INR|EUR|\$|₹|€)?\s*(\d{1,3}(?:,\d{3})*(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let ns = text as NSString
        let fullRange = NSRange(location: 0, length: ns.length)
        var candidates: [(minor: Int, hasSignal: Bool)] = []

        for match in regex.matches(in: text, range: fullRange) {
            let full = ns.substring(with: match.range)
            let raw = ns.substring(with: match.range(at: 1))
                .replacingOccurrences(of: ",", with: "")
            guard let decimal = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")),
                  decimal > 0 else { continue }

            let prefixStart = max(0, match.range.location - 20)
            let prefix = ns.substring(
                with: NSRange(location: prefixStart, length: match.range.location - prefixStart)
            ).lowercased()
            let hasCurrency = full.rangeOfCharacter(
                from: CharacterSet(charactersIn: "$₹€")
            ) != nil || ["cad", "usd", "inr", "eur"].contains { full.lowercased().contains($0) }
            let hasKeyword = moneyWords.contains { prefix.contains($0) }
            candidates.append((Money.minorUnits(decimal), hasCurrency || hasKeyword))
        }

        if let signaled = candidates.first(where: \.hasSignal) {
            return signaled.minor
        }
        return candidates.map(\.minor).max()
    }

    static func isIncome(_ text: String) -> Bool {
        let lower = text.lowercased()
        return incomeWords.contains { lower.contains($0) }
    }

    static func category(
        for text: String,
        type: EntryType,
        categories: [Category]
    ) -> Category? {
        let available = categories.filter { $0.type == type && $0.active }
        guard !available.isEmpty else { return nil }
        let lower = text.lowercased()

        for entry in categoryKeywords where entry.words.contains(where: { lower.contains($0) }) {
            if let match = available.first(where: {
                $0.id.lowercased().contains(entry.needle)
                    || $0.name.lowercased().contains(entry.needle)
            }) {
                return match
            }
        }
        return available.first
    }

    static func account(defaultAccountId: String?, accounts: [Account]) -> Account? {
        if let defaultAccountId,
           let match = accounts.first(where: { $0.id == defaultAccountId }) {
            return match
        }
        return accounts.first
    }
}
