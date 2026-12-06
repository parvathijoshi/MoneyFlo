import SwiftUI

struct SyncStatusView: View {
    let state: SyncState

    var body: some View {
        Label(state.label, systemImage: state.systemImage)
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityLabel("Sync status: \(state.label)")
    }
}
