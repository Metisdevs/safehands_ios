import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var session: SessionStore
    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false

    var body: some View {
        ZStack {
            SafeHandsStyle.canvas.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    Spacer(minLength: 56)
                    VStack(alignment: .leading, spacing: 14) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(SafeHandsStyle.teal)
                            .frame(width: 68, height: 68)
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                        Text("Safe Hands")
                            .font(.largeTitle.bold())
                            .foregroundStyle(SafeHandsStyle.ink)
                        Text("Driver workspace")
                            .font(.title3)
                            .foregroundStyle(SafeHandsStyle.muted)
                        Text("Sign in to view your trips, vehicle and driver information.")
                            .font(.body)
                            .foregroundStyle(SafeHandsStyle.muted)
                    }
                    VStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("Email").font(.subheadline.weight(.semibold))
                            TextField("name@example.com", text: $email)
                                .textContentType(.username)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(14)
                                .background(.background, in: RoundedRectangle(cornerRadius: 12))
                        }
                        VStack(alignment: .leading, spacing: 7) {
                            Text("Password").font(.subheadline.weight(.semibold))
                            HStack {
                                Group {
                                    if showPassword {
                                        TextField("Password", text: $password)
                                    } else {
                                        SecureField("Password", text: $password)
                                    }
                                }
                                .textContentType(.password)
                                Button { showPassword.toggle() } label: {
                                    Image(systemName: showPassword ? "eye.slash" : "eye")
                                        .foregroundStyle(SafeHandsStyle.muted)
                                }
                                .accessibilityLabel(showPassword ? "Hide password" : "Show password")
                            }
                            .padding(14)
                            .background(.background, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    if let error = session.errorMessage {
                        Text(error)
                            .font(.subheadline)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button {
                        Task { await session.signIn(email: email.trimmingCharacters(in: .whitespacesAndNewlines), password: password) }
                    } label: {
                        HStack {
                            if session.isBusy { ProgressView().tint(.white) }
                            Text(session.isBusy ? "Signing in…" : "Sign in")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(15)
                        .foregroundStyle(.white)
                        .background(SafeHandsStyle.teal, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .disabled(session.isBusy || email.isEmpty || password.isEmpty)
                    .opacity(email.isEmpty || password.isEmpty ? 0.65 : 1)
                    Spacer(minLength: 24)
                    Text("Your account is protected by Safe Hands.")
                        .font(.footnote)
                        .foregroundStyle(SafeHandsStyle.muted)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
        }
    }
}
