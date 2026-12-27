import ComposableArchitecture
import Defaults
import SwiftUI

struct SettingsScreen: View {
    @Default(.mirror) private var mirror
    @Default(.isLoggedIn) private var isLoggedIn
    @Default(.snowfall) private var snowfall
    @Default(.defaultQuality) private var quality
    @Default(.downloadsOnWiFi) private var onWiFi
    @Default(.automaticPictureInPicture) private var pictureInPicture

    @State private var language = AppLanguage.chosen
    @State private var isAddressPresented = false
    @Dependency(\.appRouter) private var appRouter

    var body: some View {
        Form {
            Section(L("Сайт")) {
                Button { isAddressPresented = true } label: {
                    LabeledContent(L("Адрес сайта")) { Text(verbatim: mirror.host() ?? "") }
                }
                Button {
                    appRouter.present(isLoggedIn ? .signOut : .signIn)
                } label: {
                    LabeledContent(L("Аккаунт")) { Text(verbatim: isLoggedIn ? L("Выполнен вход") : L("Войти")) }
                }
            }
            .listRowBackground(KP.surface)

            Section {
                Picker(L("Язык"), selection: $language) {
                    ForEach(AppLanguage.allCases) { Text(verbatim: $0.name).tag($0) }
                }
                Toggle(L("Снегопад"), isOn: $snowfall)
            } header: {
                Text(verbatim: L("Вид"))
            } footer: {
                Text(verbatim: language == .current
                    ? L("Названия фильмов приходят с сайта на русском.")
                    : L("Язык сменится, когда закроете приложение и откроете снова."))
            }
            .listRowBackground(KP.surface)

            Section {
                Picker(L("Качество"), selection: $quality) {
                    ForEach(DefaultQuality.allCases.filter { $0 != .ask }) { Text($0.localizedKey).tag($0) }
                }
                Toggle(L("Картинка в картинке"), isOn: $pictureInPicture)
            } header: {
                Text(verbatim: L("Плеер"))
            } footer: {
                Text(verbatim: L("Картинка в картинке включается, когда выходите из приложения во время фильма."))
            }
            .listRowBackground(KP.surface)

            Section(L("Загрузки")) {
                Toggle(L("Качать только по Wi-Fi"), isOn: $onWiFi)
            }
            .listRowBackground(KP.surface)

            Section {
                LabeledContent(L("Версия")) { Text(verbatim: AppInfo.version) }
            } footer: {
                Text(verbatim: AppInfo.upstreamCredit)
            }
            .listRowBackground(KP.surface)
        }
        .tint(.green)
        .foregroundStyle(.white)
        .scrollContentBackground(.hidden)
        .kpPage()
        .navigationTitle(L("Настройки"))
        .toolbarTitleDisplayMode(.inline)
        .onChange(of: language) { AppLanguage.choose(language) }
        .sheet(isPresented: $isAddressPresented) {
            NavigationStack {
                AddressForm { isAddressPresented = false }
                    .padding(KP.gutter)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(KP.bg)
                    .navigationTitle(L("Адрес сайта"))
                    .toolbarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium])
        }
    }
}

/// The first launch: the site's address, without which there's nothing to show.
struct WelcomeView: View {
    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            Image(.appLogo)
                .resizable()
                .scaledToFit()
                .frame(height: 64)
            Text(verbatim: "Setria")
                .font(.system(size: 34, weight: .bold))
                .padding(.top, 18)
            Text(verbatim: L("Введите адрес сайта — тот же, что на Mac."))
                .font(.system(size: 16))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
            AddressForm {}
                .padding(.top, 32)
            Spacer()
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(.horizontal, KP.gutter)
        .kpPage(fade: false)
        .interactiveDismissDisabled()
    }
}

/// The address, asked once whether it answers and saved if it does; one that doesn't can still be saved.
struct AddressForm: View {
    let onSaved: () -> Void

    @Default(.mirror) private var mirror
    @State private var text = ""
    @State private var isChecking = false
    @State private var message: String?
    @State private var refused: URL?

    var body: some View {
        VStack(spacing: 14) {
            TextField(text: $text, prompt: Text(verbatim: SiteAddress.isConfigured(mirror) ? mirror.host() ?? "" : L("https://адрес-сайта"))) {
                Text(verbatim: L("Адрес сайта"))
            }
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.go)
            .onSubmit(check)
            .font(.system(size: 17))
            .padding(.horizontal, 20)
            .frame(height: 54)
            .background(KP.surface, in: .capsule)

            Button(action: check) {
                PrimaryLabel(title: isChecking ? L("Проверяем…") : L("Продолжить"), icon: nil, loading: isChecking)
            }
            .buttonStyle(.plain)
            .disabled(isChecking || text.isEmpty)
            .opacity(text.isEmpty ? 0.45 : 1)

            if let message {
                Text(verbatim: message)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if let refused {
                Button(L("Сохранить всё равно")) { save(refused) }
                    .buttonStyle(.glass)
            }
        }
        .onChange(of: text) {
            message = nil
            refused = nil
        }
    }

    private func check() {
        guard !isChecking else { return }
        guard let url = SiteAddressCheck.normalize(text) else {
            message = L("Это не похоже на адрес сайта. Пример: https://site.example")
            return
        }

        isChecking = true
        Task {
            let outcome = await SiteAddressCheck.check(url, userAgent: Const.userAgent)
            isChecking = false

            switch outcome {
            case .reachable:
                save(url)
            case let .failed(reason):
                message = reason
                refused = url
            }
        }
    }

    private func save(_ url: URL) {
        CookiesManager.shared.setMirror(url)
        onSaved()
    }
}

struct SignInView: View {
    @Bindable var store: StoreOf<SignInFeature>
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(L("Логин или почта"), text: $store.username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField(L("Пароль"), text: $store.password)
                        .textContentType(.password)
                        .onSubmit { store.send(.submit) }
                } footer: {
                    Text(verbatim: store.status.error?.kpMessage ?? L("Тот же аккаунт сайта, что и на Mac. Пароль уходит только на сайт."))
                }
                .listRowBackground(KP.surface)

                Section {
                    Button { store.send(.submit) } label: {
                        PrimaryLabel(title: L("Войти"), icon: nil, loading: store.status.isLoading)
                    }
                    .buttonStyle(.plain)
                    .disabled(!store.canSubmit || store.status.isLoading)
                    .opacity(store.canSubmit ? 1 : 0.45)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            .scrollContentBackground(.hidden)
            .background(KP.bg)
            .navigationTitle(L("Вход"))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    BarButton("xmark", L("Закрыть")) { dismiss() }
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .presentationDetents([.medium, .large])
    }
}
