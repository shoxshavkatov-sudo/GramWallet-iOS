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
                    TextField("EQ... или UQ... адрес", text: $destination)
                        .font(.system(.body, design: .monospaced))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }

                Section("Сумма (TON)") {
                    TextField("0.0", text: $amount)
                        .keyboardType(.decimalPad)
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
                                    .fontWeight(.semibold)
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
        .preferredColorScheme(.dark)
    }
}
