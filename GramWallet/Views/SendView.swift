import SwiftUI

struct SendView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var destination = ""
    @State private var amount = ""
    @State private var comment = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Получатель") {
                    HStack {
                        TextField("EQ... или UQ... адрес", text: $destination)
                            .font(.system(.subheadline, design: .monospaced))
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)

                        Button("Вставить") {
                            if let pasted = UIPasteboard.general.string {
                                destination = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                            }
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                    }
                }

                Section {
                    TextField("0.0", text: $amount)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .keyboardType(.decimalPad)
                } header: {
                    Text("Сумма (TON)")
                } footer: {
                    Text(String(format: "Доступно: %.4f TON", viewModel.overview?.tonBalance ?? 0))
                }

                Section("Комментарий (необязательно)") {
                    TextField("Сообщение к переводу", text: $comment)
                }

                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .foregroundStyle(.red)
                            .font(.footnote)
                    }
                }

                Section {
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
                            Spacer()
                            if viewModel.isSending {
                                ProgressView()
                            } else {
                                Text("Отправить в TON Mainnet")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                    }
                    .disabled(viewModel.isSending || destination.isEmpty || amount.isEmpty)
                }
            }
            .navigationTitle("Отправить TON")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.light)
    }
}
