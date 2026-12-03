//
//  PlategaCheckoutView.swift
//  PrismMusic
//
//  Prism Plus sheet. Payment is not connected yet: the card, SBP and crypto
//  forms are placeholders, nothing is charged and the card data never leaves
//  the device. The button calls `/api/user/subscribe`, which turns on
//  Prism Plus for 30 days. The copy says so.
//

import SwiftUI

struct PlategaCheckoutView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss

    enum PaymentMethod {
        case card, sbp, crypto
    }

    enum PaymentStep {
        case form
        case processing
        case success
        case error(String)
    }

    // Input States
    @State private var paymentMethod: PaymentMethod = .card
    @State private var paymentStep: PaymentStep = .form
    @State private var cardNumber = ""
    @State private var cardExpiry = ""
    @State private var cardCvc = ""
    @State private var cardName = ""
    @State private var isSubscribing = false
    @State private var walletCopied = false

    var body: some View {
        ZStack {
            Theme.Palette.background
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    headerView

                    // Steps content switcher
                    switch paymentStep {
                    case .form:
                        formStepView
                    case .processing:
                        processingStepView
                    case .success:
                        successStepView
                    case .error(let errorMsg):
                        errorStepView(errorMsg: errorMsg)
                    }
                }
                .padding(.horizontal, Theme.Layout.screenInset)
                .padding(.top, 24)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
    }

    // MARK: - Header
    private var headerView: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Prism Plus")
                    .font(Theme.Typography.largeTitle)
                    .tracking(-0.4)
                    .foregroundStyle(Theme.Palette.textPrimary)
                Text("Подписка на 30 дней")
                    .font(Theme.Typography.secondary)
                    .foregroundStyle(Theme.Palette.textSecondary)
            }

            Spacer()

            Text("999 ₽")
                .font(Theme.Typography.title)
                .foregroundStyle(Theme.Palette.textPrimary)
        }
    }

    // MARK: - Form View (Primary UI)
    private var formStepView: some View {
        VStack(alignment: .leading, spacing: 20) {
            testModeNotice

            // Payment Method Tabs
            HStack(spacing: 6) {
                methodTabButton(title: "Карта", icon: "creditcard", method: .card)
                methodTabButton(title: "СБП", icon: "qrcode", method: .sbp)
                methodTabButton(title: "Крипта", icon: "bitcoinsign.circle", method: .crypto)
            }

            // Dynamic Inputs depending on Method
            switch paymentMethod {
            case .card:
                cardFormInputs
            case .sbp:
                sbpFormInputs
            case .crypto:
                cryptoFormInputs
            }
        }
    }

    /// Payment is not wired to a gateway; say it plainly before any input.
    private var testModeNotice: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle")
                .font(.system(size: 15))
                .foregroundStyle(Theme.Palette.textSecondary)
            Text("Оплата пока не подключена: деньги не списываются, данные карты никуда не отправляются. Кнопка внизу просто включает Prism Plus.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Layout.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .prismGlass(cornerRadius: Theme.Layout.cornerMedium)
    }

    // MARK: - Tab Button Helper
    private func methodTabButton(title: String, icon: String, method: PaymentMethod) -> some View {
        let active = paymentMethod == method
        return Button {
            withAnimation(Theme.Motion.standard) {
                paymentMethod = method
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 13))
                Text(title)
                    .font(.system(size: 14, weight: .medium))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .foregroundStyle(active ? Theme.Palette.background : Theme.Palette.textSecondary)
            .background(
                Capsule().fill(active ? Theme.Palette.textPrimary : Theme.Palette.surface)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    // MARK: - Shared pieces

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Theme.Palette.textSecondary)
    }

    private func primaryButton(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.Palette.background)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Capsule().fill(Theme.Palette.textPrimary))
                .opacity(enabled ? 1 : 0.5)
        }
        .buttonStyle(PressableStyle())
        .disabled(!enabled)
    }

    // MARK: - Card Inputs
    private var cardFormInputs: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Card Number
            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Номер карты")

                TextField("0000 0000 0000 0000", text: $cardNumber)
                    .keyboardType(.numberPad)
                    .font(.system(size: 16).monospacedDigit())
                    .checkoutFieldStyle()
                    .onChange(of: cardNumber) { _, newValue in
                        let clean = newValue.replacingOccurrences(of: " ", with: "")
                            .filter { $0.isNumber }
                        let truncated = String(clean.prefix(16))
                        var formatted = ""
                        for (index, char) in truncated.enumerated() {
                            if index > 0 && index % 4 == 0 {
                                formatted.append(" ")
                            }
                            formatted.append(char)
                        }
                        cardNumber = formatted
                    }
            }

            // Expiry & CVC Row
            HStack(spacing: 12) {
                // Expiry
                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("Срок действия")

                    TextField("ММ/ГГ", text: $cardExpiry)
                        .keyboardType(.numberPad)
                        .font(.system(size: 16).monospacedDigit())
                        .checkoutFieldStyle()
                        .onChange(of: cardExpiry) { _, newValue in
                            let clean = newValue.replacingOccurrences(of: "/", with: "")
                                .filter { $0.isNumber }
                            let truncated = String(clean.prefix(4))
                            if truncated.count >= 2 {
                                cardExpiry = "\(truncated.prefix(2))/\(truncated.suffix(from: truncated.index(truncated.startIndex, offsetBy: 2)))"
                            } else {
                                cardExpiry = truncated
                            }
                        }
                }

                // CVC
                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("CVC")

                    SecureField("•••", text: $cardCvc)
                        .keyboardType(.numberPad)
                        .font(.system(size: 16).monospacedDigit())
                        .checkoutFieldStyle()
                        .onChange(of: cardCvc) { _, newValue in
                            let clean = newValue.filter { $0.isNumber }
                            cardCvc = String(clean.prefix(3))
                        }
                }
            }

            // Owner Name
            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Имя владельца латиницей")

                TextField("IVAN IVANOV", text: $cardName)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)
                    .font(.system(size: 16))
                    .checkoutFieldStyle()
                    .onChange(of: cardName) { _, newValue in
                        let filtered = newValue.filter { char in
                            char.isLetter || char == " "
                        }
                        cardName = filtered.uppercased()
                    }
            }

            primaryButton("Включить Prism Plus", enabled: isCardValid && !isSubscribing) {
                executeSubscriptionPayment()
            }
            .padding(.top, 4)
        }
    }

    private var isCardValid: Bool {
        cardNumber.replacingOccurrences(of: " ", with: "").count == 16 &&
        cardExpiry.replacingOccurrences(of: "/", with: "").count == 4 &&
        cardCvc.count == 3 &&
        !cardName.isEmpty
    }

    // MARK: - SBP Inputs
    private var sbpFormInputs: some View {
        VStack(spacing: 16) {
            // Placeholder QR code, not a real payment link
            ZStack {
                RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                    .fill(Color.white)
                    .frame(width: 160, height: 160)

                VStack(spacing: 4) {
                    ForEach(0..<12, id: \.self) { row in
                        HStack(spacing: 4) {
                            ForEach(0..<12, id: \.self) { col in
                                Rectangle()
                                    .fill(isQrModuleFilled(row: row, col: col) ? Color.black : Color.clear)
                                    .frame(width: 9, height: 9)
                            }
                        }
                    }
                }
            }
            .opacity(0.35)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)

            Text("Оплата по СБП пока не подключена, QR-код показан для примера.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.Palette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

            primaryButton("Включить Prism Plus", enabled: !isSubscribing) {
                executeSubscriptionPayment()
            }
        }
    }

    private func isQrModuleFilled(row: Int, col: Int) -> Bool {
        // Mock corner finder patterns
        if (row < 4 && col < 4) || (row < 4 && col > 7) || (row > 7 && col < 4) {
            // Hollow corner squares
            if row == 0 || row == 3 || col == 0 || col == 3 ||
               row == 0 || row == 3 || col == 8 || col == 11 ||
               row == 8 || row == 11 || col == 0 || col == 3 {
                return true
            }
            if (row == 1 || row == 2) && (col == 1 || col == 2) { return false }
            if (row == 1 || row == 2) && (col == 9 || col == 10) { return false }
            if (row == 9 || row == 10) && (col == 1 || col == 2) { return false }
        }
        // Pseudo-random math pattern for interior modules
        return (row * 7 + col * 13) % 3 == 0 || (row * col) % 5 == 1
    }

    // MARK: - Crypto Inputs
    private var cryptoFormInputs: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    fieldLabel("Сумма")
                    Text("10,5 USDT")
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Palette.textPrimary)
                }
                Spacer()
                Text("TRC-20")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .background(Capsule().fill(Theme.Palette.surface))
            }
            .padding(Theme.Layout.cardInset)
            .prismGlass(cornerRadius: Theme.Layout.cornerMedium)

            VStack(alignment: .leading, spacing: 6) {
                fieldLabel("Адрес кошелька")

                HStack(spacing: 8) {
                    Text("TYfV1cWp8H12Jks87sz6qN1")
                        .font(.system(size: 13).monospaced())
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .checkoutFieldStyle()

                    Button {
                        UIPasteboard.general.string = "TYfV1cWp8H12Jks87sz6qN1"
                        withAnimation {
                            walletCopied = true
                        }
                        Task {
                            try? await Task.sleep(for: .seconds(2.0))
                            withAnimation { walletCopied = false }
                        }
                    } label: {
                        Image(systemName: walletCopied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.Palette.textPrimary)
                            .frame(width: 44, height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                                    .fill(Theme.Palette.surfaceElevated)
                            )
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel(walletCopied ? "Скопировано" : "Скопировать адрес")
                }
            }

            Text("Адрес для примера, не отправляйте на него деньги. Переводы не проверяются.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.Palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            primaryButton("Включить Prism Plus", enabled: !isSubscribing) {
                executeSubscriptionPayment()
            }
        }
    }

    // MARK: - Processing Step
    private var processingStepView: some View {
        LoadingStateView(label: "Включаем Prism Plus…")
    }

    // MARK: - Success Step
    private var successStepView: some View {
        EmptyStateView(
            systemImage: "checkmark.circle",
            title: "Prism Plus включён",
            message: "Подписка действует 30 дней. В настройках стал доступен фон из обложки."
        )
    }

    // MARK: - Error Step
    private func errorStepView(errorMsg: String) -> some View {
        EmptyStateView(
            systemImage: "exclamationmark.circle",
            title: "Не удалось включить Prism Plus",
            message: errorMsg
        ) {
            Button {
                withAnimation {
                    paymentStep = .form
                }
            } label: {
                Text("Повторить")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(Capsule().fill(Theme.Palette.surfaceElevated))
            }
            .buttonStyle(PressableStyle())
        }
    }

    // MARK: - Subscription Logic
    private func executeSubscriptionPayment() {
        guard app.settings.isLoggedIn else {
            paymentStep = .error("Войдите в аккаунт, чтобы включить Prism Plus")
            return
        }

        isSubscribing = true
        withAnimation {
            paymentStep = .processing
        }

        Task {
            do {
                // Simulate gateway transaction delay
                try await Task.sleep(for: .seconds(2.2))

                let response = try await app.api.subscribe(userId: app.settings.userId, action: "subscribe")
                
                if let role = response.role, role == "premium" || role == "admin" || role == "creator" {
                    app.settings.role = role
                    
                    withAnimation {
                        paymentStep = .success
                    }

                    // Auto dismiss after brief delay showing success
                    try? await Task.sleep(for: .seconds(2.2))
                    dismiss()
                } else {
                    throw APIError.invalidResponse
                }
            } catch {
                withAnimation {
                    paymentStep = .error(error.localizedDescription)
                }
            }
            isSubscribing = false
        }
    }
}

// MARK: - Field style

private extension View {
    /// Input surface of the checkout form: muted fill, hairline, corner 12.
    func checkoutFieldStyle() -> some View {
        self
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                    .fill(Theme.Palette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Layout.cornerMedium, style: .continuous)
                    .strokeBorder(Theme.Palette.border, lineWidth: 0.5)
            )
            .foregroundStyle(Theme.Palette.textPrimary)
            .tint(Theme.Palette.textPrimary)
    }
}
