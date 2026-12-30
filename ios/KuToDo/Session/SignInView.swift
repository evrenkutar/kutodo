import SwiftUI

struct SignInView: View {
    @Environment(Store.self) private var store
    @State private var server = "https://kutodo.app"
    @State private var name = ""
    @State private var password = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 160)
                    .accessibilityLabel("KuToDo")
                VStack(spacing: 16) {
                    TextField("Username", text: $name).textContentType(.username)
                    Divider()
                    SecureField("Password", text: $password)
                        .textContentType(.password)
                        .onSubmit(signIn)
                }
                .padding()
                .background(Palette.card, in: .rect(cornerRadius: 16))
                if let message = store.message {
                    Text(message).foregroundStyle(.red)
                }
                Button("Sign in", action: signIn)
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.olive)
                    .foregroundStyle(.black)
                    .buttonSizing(.flexible)
                    .controlSize(.large)
                    .disabled(name.isEmpty || password.isEmpty)
                if store.busy { ProgressView() }
                LabeledContent("Server") {
                    TextField("HTTPS address", text: $server)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.URL)
                }
                .nunito(.footnote)
                Text("Use a trusted server and device. Lists and notes are saved for offline use.")
                    .nunito(.footnote)
                if let origin = try? API.server(server) {
                    LegalLinks(origin: origin)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .disabled(store.busy)
            .frame(maxWidth: 400)
            .padding(28)
            .padding(.top, 40)
        }
        .background(Palette.paper)
    }

    private func signIn() {
        guard !name.isEmpty, !password.isEmpty else { return }
        Task {
            await store.signIn(server: server, name: name, password: password)
            password = ""
        }
    }
}

struct LegalLinks: View {
    let origin: URL

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Link("Privacy and contact", destination: origin.appending(path: "privacy"))
            Link("Service terms", destination: origin.appending(path: "terms"))
            Link("Nunito font license", destination: origin.appending(path: "fonts/Nunito-OFL.txt"))
        }
    }
}
