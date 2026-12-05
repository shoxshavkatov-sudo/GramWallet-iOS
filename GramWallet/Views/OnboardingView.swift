import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @State private var showImportSheet = false
    @State private var showSeedBackupSheet = false
    @State private var generatedWords: [String] = []
    @State private var copiedSeed = false
    @State private var seedInput = ""

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            Image("gllit_logo")
                .resizable()
                .scaledToFit()
                .frame(width: 104, height: 104)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: .white.opacity(0.08), radius: 20)

            VStack(spacing: 8) {
                Text("GLLIT WALLET")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                Text("Кошелёк в сети TON Mainnet\nWallet v4R2 · TON и GRAM")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(.horizontal)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            VStack(spacing: 12) {
                Button {
                    if let words = viewModel.generatePendingMnemonic() {
                        generatedWords = words
                        copiedSeed = false
                        showSeedBackupSheet = true
                    }
                } label: {
                    Group {
                        if viewModel.isLoading {
                            ProgressView()
                        } else {
                            Label("Создать новый кошелёк", systemImage: "plus.circle.fill")
                                .font(.headline)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(.white)
                .foregroundStyle(.black)
                .disabled(viewModel.isLoading)

                Button {
                    showImportSheet = true
                } label: {
                    Text("Импортировать по 24 словам")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .tint(.white)
                .disabled(viewModel.isLoading)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .background(Color.black.ignoresSafeArea())
        .sheet(isPresented: $showSeedBackupSheet) {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 18) {
                        Text("Запишите эти 24 слова по порядку. Они — единственный способ восстановить доступ к вашему кошельку.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(Array(generatedWords.enumerated()), id: \.offset) { index, word in
                                HStack(spacing: 6) {
                                    Text("\(index + 1).")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                        .frame(width: 24, alignment: .trailing)
                                    Text(word)
                                        .font(.subheadline.monospaced())
                                    Spacer()
                                }
                                .padding(.vertical, 9)
                                .padding(.horizontal, 10)
                                .background(Color(white: 0.11))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }

                        Button {
                            UIPasteboard.general.string = generatedWords.joined(separator: " ")
                            copiedSeed = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                copiedSeed = false
                            }
                        } label: {
                            Label(copiedSeed ? "Скопировано!" : "Скопировать 24 слова", systemImage: copiedSeed ? "checkmark" : "doc.on.doc")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .tint(.white)

                        Button {
                            Task {
                                await viewModel.addWallet(words: generatedWords)
                                if viewModel.wallet != nil {
                                    showSeedBackupSheet = false
                                }
                            }
                        } label: {
                            Group {
                                if viewModel.isLoading {
                                    ProgressView()
                                } else {
                                    Text("Я записал фразу · Открыть кошелёк")
                                        .font(.headline)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .tint(.white)
                        .foregroundStyle(.black)
                        .disabled(viewModel.isLoading)
                    }
                    .padding()
                }
                .background(Color.black.ignoresSafeArea())
                .navigationTitle("Секретная фраза")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Отмена") { showSeedBackupSheet = false }
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showImportSheet) {
            NavigationStack {
                Form {
                    Section("Сид-фраза (24 слова)") {
                        TextEditor(text: $seedInput)
                            .font(.system(.body, design: .monospaced))
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .frame(height: 150)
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
                                await viewModel.importWallet(phrase: seedInput)
                                if viewModel.wallet != nil {
                                    showImportSheet = false
                                }
                            }
                        } label: {
                            Text("Подключить кошелёк")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
                .navigationTitle("Импорт кошелька")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Закрыть") { showImportSheet = false }
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}
