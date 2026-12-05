import SwiftUI

struct LockScreenView: View {
    @ObservedObject var lockManager: AppLockManager
    var isSettingNewPin: Bool = false
    var onPinSet: ((String) -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var enteredPin = ""
    @State private var wrongShake = false

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            Image("gllit_symbol")
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)

            Text(isSettingNewPin ? "Придумайте 4-значный PIN" : "Введите PIN-код")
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
                            Task { await lockManager.authenticateWithBiometrics() }
                        } label: {
                            Image(systemName: "faceid")
                                .font(.title2)
                                .foregroundStyle(.primary)
                                .frame(width: 72, height: 72)
                        }
                    } else {
                        Color.clear.frame(width: 72, height: 72)
                    }

                    keypadButton("0") {
                        appendDigit("0")
                    }

                    Button {
                        if !enteredPin.isEmpty {
                            enteredPin.removeLast()
                        }
                    } label: {
                        Image(systemName: "delete.left")
                            .font(.title3)
                            .foregroundStyle(.primary)
                            .frame(width: 72, height: 72)
                    }
                }
            }
            .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(screenBg.ignoresSafeArea())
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
                .font(.system(size: 28, weight: .medium, design: .rounded))
                .foregroundStyle(.primary)
                .frame(width: 72, height: 72)
                .background(AppleSystemBlur())
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.7)
                )
        }
        .buttonStyle(.plain)
    }

    private func appendDigit(_ digit: String) {
        guard enteredPin.count < 4 else { return }
        enteredPin.append(digit)

        if enteredPin.count == 4 {
            if isSettingNewPin {
                let code = enteredPin
                onPinSet?(code)
                dismiss()
            } else {
                if !lockManager.verifyPin(enteredPin) {
                    UINotificationFeedbackGenerator().notificationOccurred(.error)
                    withAnimation(.spring(response: 0.12, dampingFraction: 0.2)) {
                        wrongShake = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        wrongShake = false
                        enteredPin = ""
                    }
                }
            }
        }
    }
}
