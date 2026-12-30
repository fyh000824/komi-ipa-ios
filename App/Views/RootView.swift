import SwiftUI

struct RootView: View {
    @StateObject private var auth = AuthViewModel()
    @StateObject private var ipa = IpaViewModel()

    var body: some View {
        IpaFeedView(ipa: ipa, auth: auth)
    }
}
