import Foundation

struct AccountBalance: Identifiable, Equatable {
    var id: String { account.id }
    let account: Account
    let balanceMinor: Int
}

enum BalanceEngine {
    static func balanceMinor(
        for account: Account,
        transactions: [Transaction],
        transfers: [Transfer],
        adjustments: [AccountAdjustment] = []
    ) -> Int {
        var balance = account.openingBalanceMinor + (account.adjustmentMinor ?? 0)

        for transaction in transactions where transaction.accountId == account.id {
            switch transaction.type {
            case .income:
                balance += transaction.amountMinor
            case .expense:
                balance -= transaction.amountMinor
            }
        }

        for transfer in transfers {
            if transfer.sourceAccountId == account.id {
                balance -= transfer.sourceAmountMinor
            }
            if transfer.destinationAccountId == account.id {
                balance += transfer.destinationAmountMinor
            }
        }

        for adjustment in adjustments where adjustment.accountId == account.id {
            balance += adjustment.amountMinor
        }

        return balance
    }

    static func balances(
        accounts: [Account],
        transactions: [Transaction],
        transfers: [Transfer],
        adjustments: [AccountAdjustment] = []
    ) -> [AccountBalance] {
        accounts
            .map {
                AccountBalance(
                    account: $0,
                    balanceMinor: balanceMinor(
                        for: $0,
                        transactions: transactions,
                        transfers: transfers,
                        adjustments: adjustments
                    )
                )
            }
            .sorted { $0.account.name.localizedCaseInsensitiveCompare($1.account.name) == .orderedAscending }
    }
}
