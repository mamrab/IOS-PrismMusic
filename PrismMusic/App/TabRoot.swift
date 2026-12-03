//
//  TabRoot.swift
//  PrismMusic
//
//  Bottom tabs: Главная, Поиск, Медиатека, Профиль, Настройки.
//

import SwiftUI

struct TabRoot: View {
    @Environment(AppState.self) private var app
    @State private var selection: Tab = .home
    @Binding var pendingArtistDestination: ArtistDestination?

    var body: some View {
        TabView(selection: $selection) {
            HomeView()
                .tabItem { Label("Главная", systemImage: "house") }
                .tag(Tab.home)
            SearchView(pendingArtistDestination: $pendingArtistDestination)
                .tabItem { Label("Поиск", systemImage: "magnifyingglass") }
                .tag(Tab.search)
            LibraryView()
                .tabItem { Label("Медиатека", systemImage: "square.stack") }
                .tag(Tab.library)
            AccountView()
                .tabItem { Label("Профиль", systemImage: "person.crop.circle") }
                .tag(Tab.account)
            SettingsView()
                .tabItem { Label("Настройки", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
        .tint(Theme.Palette.textPrimary)
        .onAppear(perform: Self.styleTabBar)
        .onChange(of: pendingArtistDestination) { _, dest in
            if dest != nil {
                selection = .search
            }
        }
    }

    /// Flat dark bar like the web mobile dock instead of the default translucent grey.
    private static func styleTabBar() {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemUltraThinMaterialDark)
        appearance.backgroundColor = UIColor(white: 0.04, alpha: 0.82)
        appearance.shadowColor = UIColor(white: 1, alpha: 0.08)
        let normal = UIColor(white: 0.63, alpha: 1)
        for layout in [appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance, appearance.compactInlineLayoutAppearance] {
            layout.normal.iconColor = normal
            layout.normal.titleTextAttributes = [.foregroundColor: normal]
        }
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }

    enum Tab: Hashable { case home, search, library, account, settings }
}

private extension View {
    @ViewBuilder
    func safeTabBarMinimizeBehavior() -> some View {
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }
}

