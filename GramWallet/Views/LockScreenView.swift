import SwiftUI

struct LockScreenView: View {
    @ObservedObject var lockManager: AppLockManager
    var isSettingNewPin: Bool = false
    var onPinSet: ((String) -> Void)? = nil

    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var enteredPin = ""
    @State private var firstPin = ""
    @State private var isConfirming = false
    @State private var wrongShake = false
    @State private var showResetAlert = false

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var titleText: String {
        if isSettingNewPin {
            return isConfirming ? "Повторите PIN-код" : "Придумайте 4-значный PIN"
        }
        return "Введите PIN-код"
    }

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image("gllit_symbol")
                .resizable()
                .scaledToFit()
                .frame(width: 60, height: 60)

            Text(titleText)
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(.primary)

            // 4 PIN Dots
            HStack(spacing: 18) {
                ForEach(0..<4, id: \.self) { idx in
                    Circle()
                        .fill(idx < enteredPin.count ? Color.primary : Color.primary.opacity(0.18))
                        .frame(width: 14, height: 14)
                        .scaleEffect(idx < enteredPin.count ? 1.15 : 1.0)
                        .animation(.spring(response: 0.25, dampingFraction: 0.6), value: enteredPin.count)
                }
            }
            .offset(x: wrongShake ? -10 : 0)

            Spacer()

            // Keypad
            VStack(spacing: 14) {
                ForEach([[1, 2, 3], [4, 5, 6], [7, 8, 9]], id: \.self) { row in
                    HStack(spacing: 24) {
                        ForEach(row, id: \.self) { num in
                            keypadButton("\(num)") {
                                appendDigit("\(num)")
                            }
                        }
                    }
                }

                HStack(spacing: 24) {
                    if !isSettingNewPin && lockManager.faceIDEnabled {
                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            Task { await lockManager.authenticateWithBiometrics() }
                        } label: {
                            Image(systemName: "faceid")
                                .font(.title2.weight(.medium))
                                .foregroundStyle(.primary)
                                .frame(width: 74, height: 74)
                        }
                        .buttonStyle(TrueGlassCircleButtonStyle(size: 74))
                    } else {
                        Color.clear.frame(width: 74, height: 74)
                    }

                    keypadButton("0") {
                        appendDigit("0")
                    }

                    Button {
                        if !enteredPin.isEmpty {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            enteredPin.removeLast()
                        }
                    } label: {
                        Image(systemName: "delete.left")
                            .font(.title3.weight(.medium))
                            .foregroundStyle(.primary)
                            .frame(width: 74, height: 74)
                    }
                    .buttonStyle(TrueGlassCircleButtonStyle(size: 74))
                }
            }

            if !isSettingNewPin {
                Button("Забыли PIN? Сбросить") {
                    showResetAlert = true
                }
                .font(.system(.footnote, design: .rounded, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.bottom, 12)
            } else {
                Spacer().frame(height: 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(screenBg.ignoresSafeArea())
        .alert("Сбросить PIN-код?", isPresented: $showResetAlert) {
            Button("Отмена", role: .cancel) {}
            Button("Сбросить и выйти", role: .destructive) {
                lockManager.disableLock()
                viewModel.logout()
            }
        } message: {
            Text("Для безопасности при сбросе PIN-кода нужно будет заново войти по вашей 24-словной сид-фразе.")
        }
        .onAppear {
            if !isSettingNewPin && lockManager.faceIDEnabled {
                Task { await lockManager.authenticateWithBiometrics() }
            }
        }
    }

    private func keypadButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Text(title)
                .font(.system(size: 29, weight: .medium, design: .rounded))
                .foregroundStyle(.primary)
                .frame(width: 74, height: 74)
        }
        .buttonStyle(TrueGlassCircleButtonStyle(size: 74))
    }

    private func appendDigit(_ digit: String) {
        guard enteredPin.count < 4 else { return }
        enteredPin.append(digit)

        if enteredPin.count == 4 {
            if isSettingNewPin {
                if !isConfirming {
                    firstPin = enteredPin
                    enteredPin = ""
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        isConfirming = true
                    }
                } else {
                    if enteredPin == firstPin {
                        let code = enteredPin
                        onPinSet?(code)
                        dismiss()
                    } else {
                        UINotificationFeedbackGenerator().notificationOccurred(.error)
                        triggerShake()
                        isConfirming = false
                        firstPin = ""
                    }
                }
            } else {
                if !lockManager.verifyPin(enteredPin) {
                    UINotificationFeedbackGenerator().notificationOccurred(.error)
                    triggerShake()
                }
            }
        }
    }

    private func triggerShake() {
        withAnimation(.spring(response: 0.12, dampingFraction: 0.2)) {
            wrongShake = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            wrongShake = false
            enteredPin = ""
        }
    }
}
