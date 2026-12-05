import SwiftUI
import GramCore

struct DashboardView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @State private var showSend = false
    @State private var showReceive = false
    @State private var showSeed = false
    @State private var copiedAddress = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Network badge
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 8, height: 8)
                        Text("TON Mainnet · Подключено")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.green)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.green.opacity(0.12))
                    .clipShape(Capsule())

                    // Balance Card
                    VStack(spacing: 12) {
                        Text("Общий баланс")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Text(String(format: "%.4f TON", viewModel.overview?.tonBalance ?? 0))
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        HStack(spacing: 6) {
                            Image(systemName: "bolt.circle.fill")
                                .foregroundStyle(.cyan)
                            Text(String(format: "%.2f GRAM", viewModel.overview?.gramBalance ?? 0))
                                .font(.headline)
                                .foregroundStyle(.cyan)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.cyan.opacity(0.12))
                        .clipShape(Capsule())

                        Button {
                            UIPasteboard.general.string = viewModel.friendlyAddress
                            copiedAddress = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                copiedAddress = false
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(shortAddress(viewModel.friendlyAddress))
                                    .font(.caption.monospaced())
                                Image(systemName: copiedAddress ? "checkmark" : "doc.on.doc")
                                    .font(.caption)
                            }
                            .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 22))

                    // Action Buttons
                    HStack(spacing: 14) {
                        Button {
                            showSend = true
                        } label: {
                            Label("Отправить", systemImage: "arrow.up.circle.fill")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(Color.cyan)
                                .foregroundStyle(.black)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }

                        Button {
                            showReceive = true
                        } label: {
                            Label("Получить", systemImage: "arrow.down.circle.fill")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(Color.white.opacity(0.1))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                    }

                    if let banner = viewModel.statusBanner {
                        Text(banner)
                            .font(.footnote)
                            .foregroundStyle(.green)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.green.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding()
                            .frame(maxWidth: .infinity)
                            .background(Color.red.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    // Transactions
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("История транзакций")
                                .font(.headline)
                            Spacer()
                            if viewModel.isLoading {
                                ProgressView()
                            }
                        }

                        let txs = viewModel.overview?.transactions ?? []
                        if txs.isEmpty {
                            Text("Транзакций пока нет. Пополните кошелёк на адрес выше.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 16)
                        } else {
                            ForEach(txs) { tx in
                                HStack {
                                    Image(systemName: tx.isIncoming ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill")
                                        .font(.title2)
                                        .foregroundStyle(tx.isIncoming ? .green : .orange)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tx.isIncoming ? "Получено" : "Отправлено")
                                            .font(.subheadline.weight(.semibold))
                                        Text(shortAddress(tx.counterparty))
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                        if let comment = tx.comment, !comment.isEmpty {
                                            Text(comment)
                                                .font(.caption)
                                                .foregroundStyle(.cyan)
                                        }
                                    }

                                    Spacer()

                                    Text("\(tx.isIncoming ? "+" : "-")\(String(format: "%.4f", tx.amountTON)) TON")
                                        .font(.subheadline.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(tx.isIncoming ? .green : .white)
                                }
                                .padding()
                                .background(Color.white.opacity(0.04))
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        }
                    }
                }
                .padding()
            }
            .background(Color(red: 0.03, green: 0.05, blue: 0.09).ignoresSafeArea())
            .navigationTitle("Gram Wallet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showSeed = true
                    } label: {
                        Image(systemName: "key.fill")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await viewModel.refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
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

    private func shortAddress(_ addr: String) -> String {
        guard addr.count > 12 else { return addr }
        return "\(addr.prefix(6))...\(addr.suffix(6))"
    }
}
