import SwiftUI
import UIKit

// MARK: - Темы оформления

enum AppVisualTheme: String, CaseIterable, Identifiable, Codable {
    case sage
    case lavender
    case warmSand
    case oceanDeep
    case duskRose

    var id: String { rawValue }

    var titleRu: String {
        switch self {
        case .sage: return "Шалфей"
        case .lavender: return "Лаванда"
        case .warmSand: return "Тёплый песок"
        case .oceanDeep: return "Глубина океана"
        case .duskRose: return "Закатная роза"
        }
    }

    /// Премиальные темы доступны с Pro.
    var requiresPro: Bool {
        switch self {
        case .oceanDeep, .duskRose: return true
        default: return false
        }
    }

    var accent: Color {
        switch self {
        case .sage: return Color(red: 0.30, green: 0.52, blue: 0.46)
        case .lavender: return Color(red: 0.50, green: 0.40, blue: 0.78)
        case .warmSand: return Color(red: 0.72, green: 0.52, blue: 0.32)
        case .oceanDeep: return Color(red: 0.22, green: 0.48, blue: 0.62)
        case .duskRose: return Color(red: 0.72, green: 0.36, blue: 0.48)
        }
    }

    var accentMuted: Color { accent.opacity(0.18) }

    var canvasBackground: Color {
        Color(uiColor: UIColor { tc in
            let dark = tc.userInterfaceStyle == .dark
            switch self {
            case .sage:
                return dark
                    ? UIColor(red: 0.07, green: 0.09, blue: 0.08, alpha: 1)
                    : UIColor(red: 0.96, green: 0.97, blue: 0.95, alpha: 1)
            case .lavender:
                return dark
                    ? UIColor(red: 0.08, green: 0.07, blue: 0.12, alpha: 1)
                    : UIColor(red: 0.96, green: 0.95, blue: 0.99, alpha: 1)
            case .warmSand:
                return dark
                    ? UIColor(red: 0.10, green: 0.08, blue: 0.06, alpha: 1)
                    : UIColor(red: 0.99, green: 0.96, blue: 0.92, alpha: 1)
            case .oceanDeep:
                return dark
                    ? UIColor(red: 0.05, green: 0.08, blue: 0.11, alpha: 1)
                    : UIColor(red: 0.93, green: 0.97, blue: 1.0, alpha: 1)
            case .duskRose:
                return dark
                    ? UIColor(red: 0.10, green: 0.06, blue: 0.08, alpha: 1)
                    : UIColor(red: 0.99, green: 0.94, blue: 0.96, alpha: 1)
            }
        })
    }

    var chartMood: Color {
        switch self {
        case .sage: return Color(red: 0.58, green: 0.48, blue: 0.82)
        case .lavender: return Color(red: 0.65, green: 0.45, blue: 0.85)
        case .warmSand: return Color(red: 0.85, green: 0.45, blue: 0.38)
        case .oceanDeep: return Color(red: 0.45, green: 0.65, blue: 0.95)
        case .duskRose: return Color(red: 0.85, green: 0.40, blue: 0.55)
        }
    }

    var chartEnergy: Color {
        switch self {
        case .sage: return Color(red: 0.96, green: 0.78, blue: 0.38)
        case .lavender: return Color(red: 0.95, green: 0.72, blue: 0.55)
        case .warmSand: return Color(red: 0.92, green: 0.75, blue: 0.35)
        case .oceanDeep: return Color(red: 0.55, green: 0.88, blue: 0.82)
        case .duskRose: return Color(red: 0.98, green: 0.82, blue: 0.45)
        }
    }

    var tabBarSelectedUIColor: UIColor {
        switch self {
        case .sage: return UIColor(red: 0.30, green: 0.52, blue: 0.46, alpha: 1)
        case .lavender: return UIColor(red: 0.50, green: 0.40, blue: 0.78, alpha: 1)
        case .warmSand: return UIColor(red: 0.72, green: 0.52, blue: 0.32, alpha: 1)
        case .oceanDeep: return UIColor(red: 0.22, green: 0.48, blue: 0.62, alpha: 1)
        case .duskRose: return UIColor(red: 0.72, green: 0.36, blue: 0.48, alpha: 1)
        }
    }
}

// MARK: - Пакеты ментора (стиль ответов ИИ)

enum MentorPackage: String, CaseIterable, Identifiable, Codable {
    case balanced
    case gentleCoach
    case focusCoach
    case reflectiveHints

    var id: String { rawValue }

    var titleRu: String {
        switch self {
        case .balanced: return "Базовый баланс"
        case .gentleCoach: return "Мягкий коуч"
        case .focusCoach: return "Фокус и дисциплина"
        case .reflectiveHints: return "Рефлексия и вопросы"
        }
    }

    var subtitleRu: String {
        switch self {
        case .balanced: return "Нейтральный тон, без жёсткости."
        case .gentleCoach: return "Больше поддержки и разрешения отдыхать."
        case .focusCoach: return "Короче, по делу, акцент на шагах."
        case .reflectiveHints: return "Больше наводящих вопросов, мягкий CBT-уклон."
        }
    }

    var requiresPro: Bool {
        self != .balanced
    }

    /// Добавка к системному промпту для чата и планов.
    var aiStyleSuffix: String {
        switch self {
        case .balanced:
            return ""
        case .gentleCoach:
            return " Стиль: очень мягко, валидируй чувства, избегай давления, предлагай маленькие шаги."
        case .focusCoach:
            return " Стиль: лаконично, структурируй, помогай приоритизировать, без морали."
        case .reflectiveHints:
            return " Стиль: задавай 1 короткий вопрос для размышления, избегай диагнозов, оставайся в роли коуча."
        }
    }
}

// MARK: - Настройки приложения

@MainActor
@Observable
final class AppPreferences {
    private let themeKey = "infoul.visualTheme"
    private let packageKey = "infoul.mentorPackage"
    private let remindersKey = "infoul.checkInReminders"

    var visualTheme: AppVisualTheme {
        didSet {
            UserDefaults.standard.set(visualTheme.rawValue, forKey: themeKey)
            Self.applyTabBarColors(theme: visualTheme)
        }
    }

    var mentorPackage: MentorPackage {
        didSet {
            UserDefaults.standard.set(mentorPackage.rawValue, forKey: packageKey)
        }
    }

    var checkInRemindersEnabled: Bool {
        didSet {
            UserDefaults.standard.set(checkInRemindersEnabled, forKey: remindersKey)
        }
    }

    var accent: Color { visualTheme.accent }
    var accentMuted: Color { visualTheme.accentMuted }
    var canvasBackground: Color { visualTheme.canvasBackground }
    var chartMood: Color { visualTheme.chartMood }
    var chartEnergy: Color { visualTheme.chartEnergy }

    init() {
        let td = UserDefaults.standard.string(forKey: themeKey)
        visualTheme = AppVisualTheme(rawValue: td ?? "") ?? .sage
        let pd = UserDefaults.standard.string(forKey: packageKey)
        mentorPackage = MentorPackage(rawValue: pd ?? "") ?? .balanced
        checkInRemindersEnabled = UserDefaults.standard.object(forKey: remindersKey) as? Bool ?? false
        Self.applyTabBarColors(theme: visualTheme)
    }

    func setTheme(_ theme: AppVisualTheme, isPro: Bool) {
        if theme.requiresPro, !isPro { return }
        visualTheme = theme
    }

    func setMentorPackage(_ pkg: MentorPackage, isPro: Bool) {
        if pkg.requiresPro, !isPro { return }
        mentorPackage = pkg
    }

    static func applyTabBarColors(theme: AppVisualTheme) {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemChromeMaterial)
        let c = theme.tabBarSelectedUIColor
        appearance.stackedLayoutAppearance.selected.iconColor = c
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: c]
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}
