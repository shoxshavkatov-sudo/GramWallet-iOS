import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @State private var showImportSheet = false
    @State private var showSeedBackupSheet = false
    @State private var generatedWords: [String] = []
    @State private var copiedSeed = false
    @State private var seedInput = ""

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            Circle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 240, height: 240)
                .blur(radius: 60)
                .offset(y: -120)

            VStack(spacing: 28) {
                Spacer()

                Image("gllit_logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 112, height: 112)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .overlay(LiquidGlassRim(cornerRadius: 28))
                    .shadow(color: .white.opacity(0.12), radius: 24)

                VStack(spacing: 10) {
                    Text("GLLIT WALLET")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(.white)
                    Text("TON Mainnet · Wallet v4R2\nTON и GRAM в едином стекле")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color.white.opacity(0.55))
                }

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .padding(.horizontal)
                        .multilineTextAlignment(.center)
                }

                Spacer()

                VStack(spacing: 14) {
                    Button {
                        if let words = viewModel.generatePendingMnemonic() {
                            generatedWords = words
                            copiedSeed = false
                            showSeedBackupSheet = true
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if viewModel.isLoading {
                                ProgressView().tint(.black)
                            } else {
                                Image(systemName: "plus.circle.fill")
                                Text("Создать новый кошелёк")
                                    .fontWeight(.semibold)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .foregroundStyle(.black)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                    .disabled(viewModel.isLoading)

                    Button {
                        showImportSheet = true
                    } label: {
                        Text("Импортировать по 24 словам")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: false))
                    .disabled(viewModel.isLoading)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 34)
            }
        }
        .sheet(isPresented: $showSeedBackupSheet) {
            NavigationStack {
                ScrollView {
                    VStack(spacing: 18) {
                        VStack(spacing: 6) {
                            Text("Ваша секретная фраза")
                                .font(.title3.bold())
                                .foregroundStyle(.white)
                            Text("Запишите эти 24 слова по порядку. Они — единственный способ восстановить доступ к вашему кошельку.")
                                .font(.footnote)
                                .foregroundStyle(Color.white.opacity(0.6))
                                .multilineTextAlignment(.center)
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(Array(generatedWords.enumerated()), id: \.offset) { index, word in
                                HStack(spacing: 6) {
                                    Text("\(index + 1).")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(Color.white.opacity(0.45))
                                        .frame(width: 24, alignment: .trailing)
                                    Text(word)
                                        .font(.subheadline.monospaced())
                                        .foregroundStyle(.white)
                                    Spacer()
                                }
                                .padding(.vertical, 8)
                                .padding(.horizontal, 10)
                                .liquidGlassCard(cornerRadius: 12)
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
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(LiquidGlassPillButtonStyle(prominent: false))

                        Button {
                            Task {
                                await viewModel.confirmCreatedWallet(words: generatedWords)
                                if viewModel.wallet != nil {
                                    showSeedBackupSheet = false
                                }
                            }
                        } label: {
                            HStack {
                                if viewModel.isLoading {
                                    ProgressView().tint(.black)
                                } else {
                                    Text("Я записал фразу · Открыть кошелёк")
                                        .fontWeight(.semibold)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .foregroundStyle(.black)
                        }
                        .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                        .disabled(viewModel.isLoading)
                    }
                    .padding()
                }
                .background(Color.black.ignoresSafeArea())
                .navigationTitle("Регистрация")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Отмена") { showSeedBackupSheet = false }
                            .foregroundStyle(.white)
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showImportSheet) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Введите 24 слова сид-фразы через пробел:")
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.6))

                    TextEditor(text: $seedInput)
                        .font(.system(.body, design: .monospaced))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .scrollContentBackground(.hidden)
                        .padding(12)
                        .frame(height: 160)
                        .liquidGlassCard(cornerRadius: 16)

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }

                    Button {
                        Task {
                            await viewModel.importWallet(phrase: seedInput)
                            if viewModel.wallet != nil {
                                showImportSheet = false
                            }
                        }
                    } label: {
                        Text("Подключить кошелёк")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .foregroundStyle(.black)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))

                    Spacer()
                }
                .padding()
                .background(Color.black.ignoresSafeArea())
                .navigationTitle("Импорт кошелька")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Закрыть") { showImportSheet = false }
                            .foregroundStyle(.white)
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}
