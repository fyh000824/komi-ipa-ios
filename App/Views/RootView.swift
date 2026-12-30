import SwiftUI

struct RootView: View {
    @StateObject private var auth = AuthViewModel()
    @StateObject private var ipa = IpaViewModel()

    var body: some View {
    Group {
            if auth.isSignedIn {
                IpaFeedView(ipa: ipa, auth: auth)
            } else {
                SignInView(viewModel: auth)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: auth.isSignedIn)
    }
}
