import Foundation

enum MentorService {
    static func reply(
        slot: CheckInSlot,
        mood: Int,
        energy: Int,
        userMessage: String,
        planSummary: String?
    ) -> String {
        _ = userMessage
        let soft = [
            "Ты не обязан быть продуктивным каждую минуту.",
            "Маленький шаг сегодня — уже победа.",
            "План можно подстроить под тебя, а не наоборот — я рядом."
        ]
        let push = [
            "Вижу запас сил — можно чуть поднять планку, но без перегруза.",
            "Сильный день — не повод выжечь себя завтра. Сохраняй баланс."
        ]

        var parts: [String] = []
        parts.append("Слот: \(slot.titleRu). ")

        if energy >= 4, mood >= 4 {
            parts.append(push.randomElement()!)
        } else if energy <= 2 || mood <= 2 {
            parts.append(soft.randomElement()!)
            parts.append("Давай оставим только самое важное на сегодня.")
        } else {
            parts.append("Спасибо, что поделился. Подстроим план под твоё состояние.")
        }

        if let p = planSummary, !p.isEmpty {
            let short = String(p.prefix(160))
            parts.append("Твой фокус: \(short)")
        }

        parts.append("Аффирмация: я двигаюсь к целям в своём темпе — и это нормально.")
        return parts.joined(separator: "\n\n")
    }

    /// Текст после «Подстроить план» — сейчас это **не вызов нейросети**, а ответ «ментора» по правилам (как в MVP из PDF).
    static func planAdaptationMessage(
        mood: Int,
        energy: Int,
        beforeUndone: Int,
        afterUndone: Int,
        removedTitles: [String],
        horizonSummary: String?,
        reason: AdaptReason
    ) -> String {
        var lines: [String] = []

        switch reason {
        case .noTasksToday:
            lines.append("Сегодня ещё нет задач. Добавь пару пунктов — и я смогу помочь сфокусироваться.")
        case .allDone:
            lines.append("Все задачи на сегодня закрыты — супер. Отдых или лёгкий следующий шаг тоже часть плана.")
        case .alreadyFits:
            lines.append(
                "При настроении \(mood) и энергии \(energy) список уже в комфортном объёме (\(afterUndone) активных задач) — я бы ничего не резал."
            )
            lines.append("Если хочешь сильнее упростить — снизь отметки на главной или пройди чек-ин с ментором.")
        case .alreadyStrong:
            lines.append(
                "Запас настроения и энергии хороший — держим все \(afterUndone) задач в фокусе. Не обязательно добавлять ещё: качество важнее количества."
            )
        case .simplified:
            lines.append(
                "Ты не «ленивый», если список тяжёлый — часто это перегруз. Я оставил в фокусе \(afterUndone) из \(beforeUndone) задач на сегодня."
            )
            if !removedTitles.isEmpty {
                let names = removedTitles.prefix(4).joined(separator: ", ")
                let extra = removedTitles.count > 4 ? " и ещё \(removedTitles.count - 4)" : ""
                lines.append("Убрано с сегодняшнего фокуса: \(names)\(extra). При необходимости добавь их снова в список.")
            }
        }

        if let h = horizonSummary, !h.isEmpty, reason == .simplified || reason == .alreadyFits {
            lines.append("Напомню твой фокус: \(String(h.prefix(120)))\(h.count > 120 ? "…" : "")")
        }

        return lines.joined(separator: "\n\n")
    }
}
