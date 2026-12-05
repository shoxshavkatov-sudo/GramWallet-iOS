import SwiftUI

struct LegalInfoView: View {
    let title: String
    let icon: String
    let iconColor: Color
    let items: [(heading: String, body: String)]

    @Environment(\.colorScheme) private var colorScheme

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color(white: 0.07) : .white
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(iconColor.opacity(0.16))
                            .frame(width: 48, height: 48)
                        Image(systemName: icon)
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(iconColor)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.system(.title3, design: .rounded, weight: .bold))
                        Text("GLLIT WALLET · TON Mainnet")
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(16)
                .background(cardBg)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(idx + 1). \(item.heading)")
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .foregroundStyle(.primary)
                        Text(item.body)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
            .padding()
        }
        .background(screenBg.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum LegalContent {
    static let useResponsibly: [(String, String)] = [
        ("Храните доступ к кошельку в безопасности",
         "Используйте PIN-код и Face ID для защиты входа в приложение. Не оставляйте разблокированное устройство без присмотра."),
        ("Никому не передавайте секретную фразу",
         "24 слова дают полный и безоговорочный доступ ко всем вашим средствам. Ни служба поддержки, ни разработчики никогда не запрашивают сид-фразу."),
        ("Всегда проверяйте адрес получателя",
         "Перед подтверждением перевода внимательно сверяйте первые и последние символы адреса (EQ... / UQ...) и сумму транзакции."),
        ("Будьте осторожны с подозрительными ссылками и предложениями",
         "Не подключайте кошелёк к незнакомым сайтам и ботам, обещающим бесплатные раздачи или мгновенное удвоение токенов."),
        ("Помните, что операции могут быть необратимыми",
         "Транзакции в блокчейне TON Mainnet после подписания и отправки в сеть невозможно отменить или вернуть.")
    ]

    static let termsOfUse: [(String, String)] = [
        ("Общие положения использования GLLIT Wallet",
         "GLLIT Wallet (Gram Wallet) является некастодиальным интерфейсом для взаимодействия с блокчейном TON. Вы самостоятельно управляете своими ключами и активами."),
        ("Создание и управление кошельком",
         "При создании кошелька ключи генерируются локально на вашем устройстве и сохраняются в зашифрованном iOS Keychain. Мы не имеем доступа к вашим ключам и не можем восстановить утерянную сид-фразу."),
        ("Отправка и получение Gram (TON)",
         "Вы можете отправлять и получать нативный Gram (GRAM, ранее Toncoin) и токены стандарта Jetton (GRAM, USDT, NOT) напрямую через сеть TON Mainnet."),
        ("Комиссии за операции",
         "За каждую транзакцию сеть TON взимает небольшую комиссию (газ) в TON. Размер комиссии определяется блокчейном и не поступает разработчикам приложения."),
        ("Ответственность пользователя",
         "Пользователь несёт полную ответственность за сохранность устройства, резервной копии 24 слов и корректность реквизитов при переводах."),
        ("Ограничения и прекращение использования сервиса",
         "Вы можете в любой момент прекратить использование приложения и удалить все локальные ключи через раздел «Выйти из всех кошельков».")
    ]

    static let privacyPolicy: [(String, String)] = [
        ("Сбор пользовательских данных",
         "GLLIT Wallet не требует регистрации по email, номеру телефона или паспорту и не собирает персональные данные пользователей."),
        ("Обработка и хранение информации",
         "Секретная фраза и приватные ключи Ed25519 обрабатываются исключительно локально на iPhone и хранятся в системном Keychain."),
        ("Защита данных пользователей",
         "Доступ к приложению может быть дополнительно защищён 4-значным PIN-кодом и биометрией Face ID / Touch ID."),
        ("Использование технической информации",
         "Для отображения балансов, курсов валют и отправки транзакций приложение обращается только к публичным узлам TON Mainnet (TonAPI и TonCenter) по публичному адресу кошелька."),
        ("Передача информации третьим лицам",
         "Мы не продаём, не передаём и не раскрываем данные пользователей рекламным сетям или сторонним брокерам."),
        ("Права пользователей",
         "Вы имеете полный контроль над своими данными: можете в любой момент экспортировать 24 слова, переключиться на другой кошелёк или полностью очистить локальное хранилище.")
    ]
}
