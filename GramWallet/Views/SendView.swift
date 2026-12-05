import SwiftUI

struct SendView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var destination = ""
    @State private var amount = ""
    @State private var comment = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("ПОЛУЧАТЕЛЬ")
                            .font(.caption.weight(.semibold))
                            .tracking(1.0)
                            .foregroundStyle(Color.white.opacity(0.5))
                            .padding(.horizontal, 4)

                        HStack(spacing: 10) {
                            TextField("EQ... или UQ... адрес", text: $destination)
                                .font(.system(.subheadline, design: .monospaced))
                                .foregroundStyle(.white)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)

                            Button {
                                if let pasted = UIPasteboard.general.string {
                                    destination = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                                }
                            } label: {
                                Text("Вставить")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(LiquidGlassPillButtonStyle(prominent: false))
                        }
                        .padding(14)
                        .liquidGlassCard(cornerRadius: 18)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("СУММА (TON)")
                                .font(.caption.weight(.semibold))
                                .tracking(1.0)
                                .foregroundStyle(Color.white.opacity(0.5))
                            Spacer()
                            Text(String(format: "Доступно: %.4f TON", viewModel.overview?.tonBalance ?? 0))
                                .font(.caption)
                                .foregroundStyle(Color.white.opacity(0.5))
                        }
                        .padding(.horizontal, 4)

                        TextField("0.0", text: $amount)
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .keyboardType(.decimalPad)
                            .padding(16)
                            .liquidGlassCard(cornerRadius: 18)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("КОММЕНТАРИЙ (НЕОБЯЗАТЕЛЬНО)")
                            .font(.caption.weight(.semibold))
                            .tracking(1.0)
                            .foregroundStyle(Color.white.opacity(0.5))
                            .padding(.horizontal, 4)

                        TextField("Сообщение к переводу", text: $comment)
                            .font(.subheadline)
                            .foregroundStyle(.white)
                            .padding(14)
                            .liquidGlassCard(cornerRadius: 18)
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .liquidGlassCard(cornerRadius: 14)
                    }

                    Button {
                        Task {
                            let ok = await viewModel.sendTON(
                                to: destination,
                                amountText: amount,
                                comment: comment
                            )
                            if ok { dismiss() }
                        }
                    } label: {
                        HStack {
                            if viewModel.isSending {
                                ProgressView().tint(.black)
                            } else {
                                Image(systemName: "arrow.up.circle.fill")
                                Text("Отправить в TON Mainnet")
                                    .fontWeight(.semibold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .foregroundStyle(.black)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                    .disabled(viewModel.isSending || destination.isEmpty || amount.isEmpty)
                    .padding(.top, 8)
                }
                .padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Отправить TON")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.white)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
