import SwiftUI
import GramCore

struct WalletAssetItem: Identifiable {
    let id: String
    let imageName: String
    let name: String
    let symbol: String
    let amount: Double
    let decimals: Int
    let rate: AssetRate
    let contractAddress: String?
}

struct AssetDetailView: View {
    let asset: WalletAssetItem
    let onSend: () -> Void
    let onReceive: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var copiedContract = false

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color(white: 0.08) : .white
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Asset Hero Card
                    VStack(spacing: 14) {
                        Image(asset.imageName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 64, height: 64)
                            .clipShape(Circle())
                            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)

                        VStack(spacing: 4) {
                            Text("\(String(format: "%.\(asset.decimals)f", asset.amount)) \(asset.symbol)")
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .foregroundStyle(.primary)

                            Text(String(format: "$%.2f", asset.amount * asset.rate.usdPrice))
                                .font(.title3.weight(.medium))
                                .foregroundStyle(.secondary)
                        }

                        if asset.rate.usdPrice > 0 {
                            HStack(spacing: 8) {
                                Text(asset.rate.usdPrice < 0.01 ? String(format: "1 %@ = $%.5f", asset.symbol, asset.rate.usdPrice) : String(format: "1 %@ = $%.3f", asset.symbol, asset.rate.usdPrice))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)

                                if let diff = asset.rate.diff24h, !diff.isEmpty {
                                    let isPos = diff.hasPrefix("+")
                                    Text(diff)
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(isPos ? .green : .red)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background((isPos ? Color.green : Color.red).opacity(0.14))
                                        .clipShape(Capsule())
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                    // Action Buttons
                    HStack(spacing: 28) {
                        VStack(spacing: 8) {
                            StretchyGlassCircleButton(icon: "arrow.up", size: 58, iconSize: 20) {
                                dismiss()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                    onSend()
                                }
                            }
                            Text("Отправить")
                                .font(.caption.weight(.medium))
                        }

                        VStack(spacing: 8) {
                            StretchyGlassCircleButton(icon: "arrow.down", size: 58, iconSize: 20) {
                                dismiss()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                    onReceive()
                                }
                            }
                            Text("Получить")
                                .font(.caption.weight(.medium))
                        }
                    }
                    .padding(.vertical, 4)

                    // Network & Contract Info
                    VStack(spacing: 0) {
                        HStack {
                            Text("Сеть")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("TON Mainnet")
                                .fontWeight(.medium)
                        }
                        .font(.subheadline)
                        .padding(16)

                        if let contract = asset.contractAddress {
                            Divider()
                            Button {
                                UIPasteboard.general.string = contract
                                copiedContract = true
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                    copiedContract = false
                                }
                            } label: {
                                HStack {
                                    Text("Смарт-контракт")
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text(copiedContract ? "Скопировано!" : "\(contract.prefix(6))...\(contract.suffix(6))")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(copiedContract ? .green : .primary)
                                    Image(systemName: copiedContract ? "checkmark" : "doc.on.doc")
                                        .font(.caption)
                                        .foregroundStyle(copiedContract ? .green : .secondary)
                                }
                                .font(.subheadline)
                                .padding(16)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .padding()
            }
            .background(screenBg.ignoresSafeArea())
            .navigationTitle(asset.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}
