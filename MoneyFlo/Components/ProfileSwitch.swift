import SwiftUI

struct ProfileSwitch: View {
    @Binding var scope: ProfileScope

    var body: some View {
        Picker("Profile view", selection: $scope) {
            ForEach(ProfileScope.allCases) { scope in
                Text(scope.displayName).tag(scope)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityLabel("Profile view")
    }
}
