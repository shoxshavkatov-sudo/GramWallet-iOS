import SwiftUI

struct SendView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var initialDestination: String = ""
    var initialAmount: String = ""
    var initialComment: String = ""

    @State private var destination = ""
    @State private var amount = ""
    @State private var comment = ""
    @State private var sentAmountDisplay = ""
    @State private var showSentOverlay = false
    @State private var justPasted = false

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color(white: 0.08) : .white
    }

    var body: some View {
        NavigationStack {
            ZStack {
                screenBg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        // Amount Card
                        VStack(spacing: 10) {
                            HStack {
                                Text("СУММА")
                                    .font(.caption.weight(.semibold))
                                    .tracking(0.8)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("MAX") {
                                    let available = max(0, (viewModel.overview?.tonBalance ?? 0) - 0.01)
                                    amount = String(format: "%.4f", available)
                                }
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.08))
                                .clipShape(Capsule())
                            }

                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                TextField("0.00", text: $amount)
                                    .font(.system(size: 40, weight: .bold, design: .rounded))
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.leading)
                                Text("GRAM")
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }

                            HStack {
                                Text(String(format: "Доступно: %.4f GRAM (комиссия ~0.005 GRAM)", viewModel.overview?.tonBalance ?? 0))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                            }
                        }
                        .padding(18)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.7)
                        )

                        // Recipient Card
                        VStack(alignment: .leading, spacing: 10) {
                            Text("ПОЛУЧАТЕЛЬ")
                                .font(.caption.weight(.semibold))
                                .tracking(0.8)
                                .foregroundStyle(.secondary)

                            HStack(spacing: 10) {
                                TextField("EQ... или UQ... адрес", text: $destination)
                                    .font(.system(.subheadline, design: .monospaced))
                                    .autocorrectionDisabled()
                                    .textInputAutocapitalization(.never)

                                Button {
                                    if let pasted = UIPasteboard.general.string {
                                        destination = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                            justPasted = true
                                        }
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                                            withAnimation { justPasted = false }
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: justPasted ? "checkmark" : "doc.on.clipboard")
                                            .font(.system(size: 11, weight: .semibold))
                                        Text(justPasted ? "Вставлено" : "Вставить")
                                            .font(.caption.weight(.semibold))
                                    }
                                    .foregroundStyle(justPasted ? .green : .primary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                }
                                .buttonStyle(TrueGlassCapsuleButtonStyle(tint: justPasted ? .green : .clear))
                            }
                        }
                        .padding(18)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.7)
                        )

                        // Comment Card
                        VStack(alignment: .leading, spacing: 10) {
                            Text("КОММЕНТАРИЙ")
                                .font(.caption.weight(.semibold))
                                .tracking(0.8)
                                .foregroundStyle(.secondary)

                            TextField("Необязательно", text: $comment)
                                .font(.subheadline)
                        }
                        .padding(18)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.7)
                        )

                        if let error = viewModel.errorMessage {
                            Text(error)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.red.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        Button {
                            Task {
                                let cleanAmt = amount.replacingOccurrences(of: ",", with: ".")
                                let ok = await viewModel.sendTON(
                                    to: destination,
                                    amountText: cleanAmt,
                                    comment: comment
                                )
                                if ok {
                                    sentAmountDisplay = "\(cleanAmt) TON"
                                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                                        showSentOverlay = true
                                    }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                                        dismiss()
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if viewModel.isSending {
                                    ProgressView().tint(.primary)
                                } else {
                                    Image(systemName: "arrow.up.circle.fill")
                                    Text("Отправить")
                                        .font(.headline)
                                }
                            }
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                        }
                        .buttonStyle(TrueGlassCapsuleButtonStyle(tint: .blue))
                        .disabled(viewModel.isSending || destination.isEmpty || amount.isEmpty)
                        .padding(.top, 6)
                    }
                    .padding()
                }

                // Sent Confirmation Overlay with GLLIT logo
                if showSentOverlay {
                    ZStack {
                        screenBg.opacity(0.95).ignoresSafeArea()
                        VStack(spacing: 18) {
                            Image("gllit_symbol")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 64, height: 64)

                            Text("Отправлено!")
                                .font(.title2.bold())
                                .foregroundStyle(.primary)

                            Text("-\(sentAmountDisplay)")
                                .font(.title3.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.green)

                            Text("Транзакция отправлена в TON Mainnet")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .padding(32)
                        .background(cardBg)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .shadow(color: .black.opacity(0.15), radius: 24, y: 10)
                        .padding(32)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
                }
            }
            .navigationTitle("Отправить TON")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
            }
            .onAppear {
                viewModel.errorMessage = nil
                if !initialDestination.isEmpty { destination = initialDestination }
                if !initialAmount.isEmpty { amount = initialAmount }
                if !initialComment.isEmpty { comment = initialComment }
            }
        }
    }
}
