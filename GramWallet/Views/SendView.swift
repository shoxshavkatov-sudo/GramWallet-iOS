import SwiftUI

struct SendView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @EnvironmentObject var lockManager: AppLockManager
    @ObservedObject private var addressBook = AddressBookStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var initialDestination: String = ""
    var initialAmount: String = ""
    var initialComment: String = ""
    var initialSymbol: String = "GRAM"

    @State private var selectedSymbol = "GRAM"
    @State private var destination = ""
    @State private var amount = ""
    @State private var comment = ""
    @State private var sentAmountDisplay = ""
    @State private var showSentOverlay = false
    @State private var justPasted = false
    @State private var showQRScanner = false
    @State private var showContacts = false

    private let tokens = ["GRAM", "USDT", "NOT"]

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color(white: 0.08) : .white
    }

    private var availableBalance: Double {
        switch selectedSymbol {
        case "USDT": return viewModel.overview?.usdtBalance ?? 0
        case "NOT": return viewModel.overview?.notBalance ?? 0
        default: return viewModel.overview?.tonBalance ?? 0
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                screenBg.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        // Amount + Token Card
                        VStack(spacing: 12) {
                            HStack {
                                Text("СУММА")
                                    .font(.caption.weight(.semibold))
                                    .tracking(0.8)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("MAX") {
                                    let reserve = selectedSymbol == "GRAM" ? 0.01 : 0.0
                                    let available = max(0, availableBalance - reserve)
                                    amount = String(format: "%.4f", available)
                                }
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.08))
                                .clipShape(Capsule())
                            }

                            HStack(alignment: .center, spacing: 10) {
                                TextField("0.00", text: $amount)
                                    .font(.system(size: 38, weight: .bold, design: .rounded))
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.leading)

                                Menu {
                                    ForEach(tokens, id: \.self) { sym in
                                        Button {
                                            selectedSymbol = sym
                                        } label: {
                                            Label(sym, systemImage: selectedSymbol == sym ? "checkmark" : "circle")
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 5) {
                                        Text(selectedSymbol)
                                            .font(.subheadline.weight(.bold))
                                        Image(systemName: "chevron.down")
                                            .font(.caption2.weight(.bold))
                                    }
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color.primary.opacity(0.08))
                                    .clipShape(Capsule())
                                }
                            }

                            HStack {
                                Text(String(format: "Доступно: %.4f %@", availableBalance, selectedSymbol))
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

                        // Recipient Card (with .ton DNS, QR Scanner, Address Book, Paste)
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("ПОЛУЧАТЕЛЬ")
                                    .font(.caption.weight(.semibold))
                                    .tracking(0.8)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if !addressBook.contacts.isEmpty {
                                    Button {
                                        showContacts = true
                                    } label: {
                                        Label("Контакты", systemImage: "person.crop.circle")
                                            .font(.caption2.weight(.semibold))
                                    }
                                }
                            }

                            HStack(spacing: 8) {
                                TextField("UQ..., EQ... или name.ton", text: $destination)
                                    .font(.system(.subheadline, design: .monospaced))
                                    .autocorrectionDisabled()
                                    .textInputAutocapitalization(.never)

                                Button {
                                    showQRScanner = true
                                } label: {
                                    Image(systemName: "qrcode.viewfinder")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(.primary)
                                }
                                .buttonStyle(TrueGlassCircleButtonStyle(size: 36))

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
                                    HStack(spacing: 4) {
                                        Image(systemName: justPasted ? "checkmark" : "doc.on.clipboard")
                                            .font(.system(size: 11, weight: .semibold))
                                        Text(justPasted ? "OK" : "Вставить")
                                            .font(.caption.weight(.semibold))
                                    }
                                    .foregroundStyle(justPasted ? .green : .primary)
                                    .padding(.horizontal, 11)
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
                                let authed = await lockManager.authenticateTransaction(
                                    reason: "Подтвердите отправку \(amount) \(selectedSymbol)"
                                )
                                guard authed else { return }

                                let cleanAmt = amount.replacingOccurrences(of: ",", with: ".")
                                let ok = await viewModel.sendAsset(
                                    symbol: selectedSymbol,
                                    to: destination,
                                    amountText: cleanAmt,
                                    comment: comment
                                )
                                if ok {
                                    sentAmountDisplay = "\(cleanAmt) \(selectedSymbol)"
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
                                    Text("Отправить \(selectedSymbol)")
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

                // Sent Confirmation Overlay
                if showSentOverlay {
                    ZStack {
                        screenBg.opacity(0.95).ignoresSafeArea()
                        VStack(spacing: 18) {
                            Image("gllit_symbol")
                                .resizable()
                                .renderingMode(.template)
                                .foregroundStyle(.primary)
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
            .navigationTitle("Отправить")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
            }
            .onAppear {
                viewModel.errorMessage = nil
                selectedSymbol = initialSymbol
                if !initialDestination.isEmpty { destination = initialDestination }
                if !initialAmount.isEmpty { amount = initialAmount }
                if !initialComment.isEmpty { comment = initialComment }
            }
            .sheet(isPresented: $showQRScanner) {
                QRScannerSheet { scanned in
                    let trimmed = scanned.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let url = URL(string: trimmed),
                       let scheme = url.scheme?.lowercased() {
                        if scheme == "ton" {
                            destination = url.lastPathComponent
                            if let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
                               let amtItem = comps.queryItems?.first(where: { $0.name == "amount" })?.value,
                               let nano = UInt64(amtItem) {
                                amount = String(format: "%.4f", Double(nano) / 1_000_000_000.0)
                            }
                            return
                        } else if scheme == "tc" || scheme == "tonconnect" {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                viewModel.handleIncomingURL(url)
                            }
                            return
                        }
                    }
                    destination = trimmed
                }
            }
            .confirmationDialog("Выбрать контакт", isPresented: $showContacts, titleVisibility: .visible) {
                ForEach(addressBook.contacts) { contact in
                    Button("\(contact.name) (\(contact.address.prefix(6))...)") {
                        destination = contact.address
                    }
                }
                Button("Отмена", role: .cancel) {}
            }
        }
    }
}
