import PhotosUI
import SwiftUI
import UIKit

struct MoneyChatView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var photoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var isSendingReceipt = false
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var showClearConfirmation = false
    @State private var pendingDelete: ChatMessage?

    private var messages: [ChatMessage] {
        environment.allChatMessages
    }

    var body: some View {
        NavigationStack {
            messageList
                .safeAreaInset(edge: .bottom) {
                    composer
                }
                .themedScreen()
                .navigationTitle(Theme.copy("Money Chat", "The Wire"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { dismiss() }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            Button(role: .destructive) {
                                showClearConfirmation = true
                            } label: {
                                Label("Clear chat", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
                .sheet(isPresented: $showCamera) {
                    ChatCameraPicker { data in
                        Task { await handleReceipt(data) }
                    }
                }
                .onChange(of: photoItem) { _, item in
                    guard let item else { return }
                    Task {
                        if let data = try? await item.loadTransferable(type: Data.self) {
                            await handleReceipt(data)
                        }
                        photoItem = nil
                    }
                }
                .confirmationDialog(
                    "Clear this chat?",
                    isPresented: $showClearConfirmation,
                    titleVisibility: .visible
                ) {
                    Button("Clear chat", role: .destructive) {
                        Task { await environment.clearChat() }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Messages are removed from your account. Logged transactions stay in the ledger.")
                }
                .confirmationDialog(
                    "Delete this message?",
                    isPresented: Binding(
                        get: { pendingDelete != nil },
                        set: { if !$0 { pendingDelete = nil } }
                    ),
                    titleVisibility: .visible
                ) {
                    Button("Delete", role: .destructive) {
                        if let message = pendingDelete {
                            Task { try? await environment.deleteChatMessage(id: message.id) }
                        }
                        pendingDelete = nil
                    }
                    Button("Cancel", role: .cancel) {
                        pendingDelete = nil
                    }
                } message: {
                    Text("Logged transactions are unaffected.")
                }
                .alert("Couldn't do that", isPresented: $showError) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(errorMessage)
                }
        }
    }

    private var emptyChatState: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.primaryPale)
                    .frame(width: 76, height: 76)
                Image(systemName: "bubble.left.and.bubble.right")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(Theme.primary)
            }
            Text("Start the money talk")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            Text(
                Theme.copy(
                    "Send a note, snap a receipt, and log it in one tap.",
                    "Send a note, snap a receipt, and put it on the books."
                )
            )
            .font(.footnote)
            .foregroundStyle(Theme.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 30)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            List {
                if !environment.chatMessages.isEmpty {
                    Section {
                        Button("Load older messages") {
                            Task { await environment.loadOlderChatMessages() }
                        }
                        .font(.footnote)
                    }
                    .listRowBackground(Color.clear)
                }

                if messages.isEmpty {
                    emptyChatState
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(messages) { message in
                        ChatMessageRow(message: message)
                            .id(message.id)
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    pendingDelete = message
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .onChange(of: messages.count) { _, _ in
                scrollToBottom(proxy)
            }
            .onAppear {
                scrollToBottom(proxy, animated: false)
            }
        }
    }

    private var composer: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                quickChip("Log expense") { text = "Spent " }
                quickChip("Log income") { text = "Earned " }
                Spacer()
                if isSendingReceipt {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            HStack(spacing: 10) {
                Button {
                    showCamera = true
                } label: {
                    Image(systemName: "camera.fill")
                        .font(.title3)
                        .foregroundStyle(Theme.primary)
                }
                .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
                .accessibilityLabel("Open camera")
                .buttonStyle(.plain)

                PhotosPicker(selection: $photoItem, matching: .images) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.title3)
                        .foregroundStyle(Theme.primary)
                }
                .accessibilityLabel("Attach receipt photo")
                .disabled(isSendingReceipt)

                TextField(Theme.copy("Send a money note…", "Send it…"), text: $text, axis: .vertical)
                    .lineLimit(1...3)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Theme.cardAlt, in: Capsule())
                    .accessibilityIdentifier("chatComposer")

                Button {
                    sendText()
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Theme.primary)
                }
                .accessibilityLabel("Send message")
                .accessibilityIdentifier("chatSendButton")
                .buttonStyle(.plain)
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSendingReceipt)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(Theme.card)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.cardBorder)
                .frame(height: 1)
        }
    }

    private func quickChip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Theme.primaryPale, in: Capsule())
                .foregroundStyle(Theme.primary)
        }
        .buttonStyle(.plain)
    }

    private func sendText() {
        let outgoing = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !outgoing.isEmpty else { return }
        text = ""
        Task {
            do {
                try await environment.sendChatMessage(text: outgoing)
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
        }
    }

    private func handleReceipt(_ data: Data) async {
        isSendingReceipt = true
        defer { isSendingReceipt = false }
        do {
            try await environment.sendChatReceipt(imageData: data)
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool = true) {
        guard let last = messages.last else { return }
        DispatchQueue.main.async {
            if animated {
                withAnimation {
                    proxy.scrollTo(last.id, anchor: .bottom)
                }
            } else {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }
}

// MARK: - Message row

private struct ChatMessageRow: View {
    let message: ChatMessage
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            bubble
            if let draft = message.draft, message.actionStatus == .pending {
                ChatActionCard(message: message, draft: draft)
            } else if message.actionStatus == .confirmed, let draft = message.draft {
                Label(
                    "Logged \(environment.formattedFromBase(minor: draft.amountMinor))",
                    systemImage: "checkmark.seal.fill"
                )
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.income)
                .accessibilityIdentifier("chatLoggedLabel")
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var bubble: some View {
        VStack(alignment: .leading, spacing: 6) {
            if message.kind == .receipt {
                if let image = ChatReceiptStore.image(named: message.receiptFilename, uid: message.ownerId) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                } else {
                    Label(
                        "Receipt saved on the device that added it",
                        systemImage: "photo.badge.exclamationmark"
                    )
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                }
            }

            if !message.text.isEmpty {
                Text(message.text)
                    .font(.subheadline)
            }

            Text(message.createdAt, style: .time)
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(12)
        .background(Theme.primaryPale, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .foregroundStyle(Theme.textPrimary)
        .frame(maxWidth: 300, alignment: .leading)
    }
}

// MARK: - Confirm card

private struct ChatActionCard: View {
    let message: ChatMessage

    @Environment(AppEnvironment.self) private var environment

    @State private var type: EntryType
    @State private var amountText: String
    @State private var categoryID: String
    @State private var accountID: String
    @State private var date: Date
    @State private var description: String
    @State private var isSaving = false
    @State private var errorMessage = ""
    @State private var showError = false

    init(message: ChatMessage, draft: ChatTransactionDraft) {
        self.message = message
        _type = State(initialValue: draft.type)
        _amountText = State(
            initialValue: draft.amountMinor > 0
                ? NSDecimalNumber(decimal: Money.decimal(minor: draft.amountMinor)).stringValue
                : ""
        )
        _categoryID = State(initialValue: draft.categoryId)
        _accountID = State(initialValue: draft.accountId)
        _date = State(initialValue: draft.date)
        _description = State(initialValue: draft.description)
    }

    private var categories: [Category] {
        environment.categories.filter { $0.type == type && $0.active }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Theme.copy("Log this?", "Log it?"))
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(message.kind == .receipt ? "Receipt" : "Message")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
            }

            Picker("Type", selection: $type) {
                ForEach(EntryType.allCases) { entryType in
                    Text(entryType.displayName).tag(entryType)
                }
            }
            .pickerStyle(.segmented)

            HStack(spacing: 8) {
                TextField("Amount", text: $amountText)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.roundedBorder)
                Picker("Account", selection: $accountID) {
                    Text("Account").tag("")
                    ForEach(environment.accounts) { account in
                        Text("\(account.name) (\(account.currency.rawValue))").tag(account.id)
                    }
                }
                .labelsHidden()
            }

            Picker("Category", selection: $categoryID) {
                Text("Category").tag("")
                ForEach(categories) { category in
                    Text("\(CategoryEmoji.emoji(for: category)) \(CategoryVibes.name(for: category))")
                        .tag(category.id)
                }
            }

            if let account = environment.account(for: accountID), account.currency != environment.baseCurrency {
                Text("The amount is entered in \(account.currency.rawValue); the household ledger converts it at the locked rate.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textSecondary)
            }

            if environment.accounts.isEmpty {
                Text("Add a money pot first from More → Stashes.")
                    .font(.caption)
                    .foregroundStyle(Theme.warning)
            }

            HStack {
                Button(Theme.copy("Dismiss", "Pass")) {
                    Task { await environment.dismissChatAction(messageId: message.id) }
                }
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)

                Spacer()

                Button(Theme.copy("Confirm", "Log it")) {
                    confirm()
                }
                .font(.footnote.weight(.semibold))
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(Theme.primary)
                .accessibilityIdentifier("chatConfirmButton")
                .disabled(accountID.isEmpty || categoryID.isEmpty || amountText.isEmpty || isSaving)
            }
        }
        .padding()
        .themeCard()
        .onAppear(perform: applyDefaults)
        .onChange(of: type) { _, _ in
            if !categories.contains(where: { $0.id == categoryID }) {
                categoryID = categories.first?.id ?? ""
            }
        }
        .alert("Couldn't log it", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private func applyDefaults() {
        if accountID.isEmpty {
            accountID = environment.chatDefaultAccountID ?? environment.accounts.first?.id ?? ""
        }
        if categoryID.isEmpty || !categories.contains(where: { $0.id == categoryID }) {
            categoryID = categories.first?.id ?? ""
        }
    }

    private func confirm() {
        guard let decimal = Decimal(string: amountText, locale: Locale(identifier: "en_US_POSIX")),
              Money.minorUnits(decimal) > 0 else {
            errorMessage = LedgerError.amountMustBePositive.localizedDescription
            showError = true
            return
        }
        isSaving = true
        Task {
            do {
                try await environment.confirmChatAction(
                    messageId: message.id,
                    type: type,
                    amountMinor: Money.minorUnits(decimal),
                    accountId: accountID,
                    categoryId: categoryID,
                    date: date,
                    description: description
                )
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isSaving = false
        }
    }
}

// MARK: - Camera

private struct ChatCameraPicker: UIViewControllerRepresentable {
    let onImage: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: ChatCameraPicker

        init(_ parent: ChatCameraPicker) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage,
               let data = image.jpegData(compressionQuality: 0.85) {
                parent.onImage(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
