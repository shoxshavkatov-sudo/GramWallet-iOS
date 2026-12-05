import SwiftUI
import GramCore

struct DashboardView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @State private var showSend = false
    @State private var showReceive = false
    @State private var showSeed = false
    @State private var copiedAddress = false

    private let tgBg = Color(red: 0.055, green: 0.086, blue: 0.129)      // #0E1621
    private let tgCard = Color(red: 0.090, green: 0.129, blue: 0.169)    // #17212B
    private let tgBlue = Color(red: 0.165, green: 0.671, blue: 0.933)    // #2AABEE

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // Status pill
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 7, height: 7)
                        Text("TON Mainnet · Подключено")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.green)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Color.green.opacity(0.12))
                    .clipShape(Capsule())

                    // Hero Balance (Telegram Wallet style)
                    VStack(spacing: 10) {
                        Text("Баланс кошелька")
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.55))

                        Text(String(format: "%.4f TON", viewModel.overview?.tonBalance ?? 0))
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        Button {
                            UIPasteboard.general.string = viewModel.friendlyAddress
                            copiedAddress = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                copiedAddress = false
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(copiedAddress ? "Адрес скопирован!" : shortAddress(viewModel.friendlyAddress))
                                    .font(.caption.monospaced())
                                Image(systemName: copiedAddress ? "checkmark" : "doc.on.doc")
                                    .font(.caption2)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(tgCard)
                            .foregroundStyle(copiedAddress ? .green : Color.white.opacity(0.75))
                            .clipShape(Capsule())
                        }
                    }
                    .padding(.top, 4)

                    // Circular Action Buttons (like Telegram @wallet)
                    HStack(spacing: 22) {
                        tgActionButton(title: "Отправить", icon: "arrow.up") {
                            showSend = true
                        }
                        tgActionButton(title: "Получить", icon: "arrow.down") {
                            showReceive = true
                        }
                        tgActionButton(title: "QR-код", icon: "qrcode") {
                            showReceive = true
                        }
                        tgActionButton(title: "Сид-фраза", icon: "key.fill") {
                            showSeed = true
                        }
                    }
                    .padding(.vertical, 6)

                    if let banner = viewModel.statusBanner {
                        Text(banner)
                            .font(.footnote)
                            .foregroundStyle(.green)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .background(Color.green.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .background(Color.red.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    // Assets Section
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Активы")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.6))
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            assetRow(
                                name: "Toncoin",
                                symbol: "TON",
                                amount: String(format: "%.4f", viewModel.overview?.tonBalance ?? 0),
                                icon: "diamond.fill",
                                iconColor: tgBlue
                            )
                            Divider().background(Color.white.opacity(0.07)).padding(.leading, 56)
                            assetRow(
                                name: "Gram",
                                symbol: "GRAM",
                                amount: String(format: "%.2f", viewModel.overview?.gramBalance ?? 0),
                                icon: "bolt.fill",
                                iconColor: .cyan
                            )
                        }
                        .background(tgCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // Transactions Section
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("История транзакций")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.white.opacity(0.6))
                            Spacer()
                            if viewModel.isLoading {
                                ProgressView().scaleEffect(0.8)
                            }
                        }
                        .padding(.horizontal, 4)

                        let txs = viewModel.overview?.transactions ?? []
                        if txs.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "tray")
                                    .font(.title2)
                                    .foregroundStyle(Color.white.opacity(0.35))
                                Text("Транзакций пока нет")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.white.opacity(0.65))
                                Text("Пополните кошелёк на ваш адрес UQ...")
                                    .font(.caption)
                                    .foregroundStyle(Color.white.opacity(0.45))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                            .background(tgCard)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        } else {
                            VStack(spacing: 0) {
                                ForEach(Array(txs.enumerated()), id: \.element.id) { idx, tx in
                                    HStack(spacing: 12) {
                                        ZStack {
                                            Circle()
                                                .fill((tx.isIncoming ? Color.green : tgBlue).opacity(0.16))
                                                .frame(width: 40, height: 40)
                                            Image(systemName: tx.isIncoming ? "arrow.down.left" : "arrow.up.right")
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(tx.isIncoming ? .green : tgBlue)
                                        }

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(tx.isIncoming ? "Получено" : "Отправлено")
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.white)
                                            Text(shortAddress(tx.counterparty))
                                                .font(.caption.monospaced())
                                                .foregroundStyle(Color.white.opacity(0.5))
                                            if let comment = tx.comment, !comment.isEmpty {
                                                Text(comment)
                                                    .font(.caption)
                                                    .foregroundStyle(tgBlue)
                                            }
                                        }

                                        Spacer()

                                        Text("\(tx.isIncoming ? "+" : "-")\(String(format: "%.4f", tx.amountTON)) TON")
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(tx.isIncoming ? .green : .white)
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 12)

                                    if idx < txs.count - 1 {
                                        Divider().background(Color.white.opacity(0.07)).padding(.leading, 66)
                                    }
                                }
                            }
                            .background(tgCard)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(tgBg.ignoresSafeArea())
            .navigationTitle("TonNova")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await viewModel.refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .foregroundStyle(tgBlue)
                    }
                }
            }
            .refreshable {
                await viewModel.refresh()
            }
            .sheet(isPresented: $showSend) {
                SendView()
            }
            .sheet(isPresented: $showReceive) {
                ReceiveView()
            }
            .sheet(isPresented: $showSeed) {
                SeedPhraseView()
            }
        }
    }

    private func tgActionButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(tgBlue)
                        .frame(width: 52, height: 52)
                    Image(systemName: icon)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                }
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.85))
            }
        }
    }

    private func assetRow(name: String, symbol: String, amount: String, icon: String, iconColor: Color) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.18))
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.headline)
                    .foregroundStyle(iconColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(symbol)
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.5))
            }

            Spacer()

            Text("\(amount) \(symbol)")
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func shortAddress(_ addr: String) -> String {
        guard addr.count > 12 else { return addr }
        return "\(addr.prefix(6))...\(addr.suffix(6))"
    }
}
