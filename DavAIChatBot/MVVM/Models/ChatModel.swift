import Foundation

enum ChatModel: String, CaseIterable, Identifiable {
    case luna = "gpt-6-luna"
    case terra = "gpt-6.1-terra"
    case sol61 = "gpt-6.1-sol"
    case sol = "gpt-6.2-sol"
    case astraBase = "gpt-6-astra"
    case astra62 = "gpt-6.2-astra"
    case astra63 = "gpt-6.3-astra"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .luna: return "GPT-6 Luna"
        case .terra: return "GPT-6.1 Terra"
        case .sol61: return "GPT-6.1 Sol"
        case .sol: return "GPT-6.2 Sol"
        case .astraBase: return "GPT-6 Astra"
        case .astra62: return "GPT-6.2 Astra"
        case .astra63: return "GPT-6.3 Astra"
        }
    }

    var detail: String {
        switch self {
        case .luna: return "Fast and efficient for everyday chat"
        case .terra: return "Fast, capable answers"
        case .sol61: return "Balanced model for everyday work"
        case .sol: return "Latest everyday model for detailed work"
        case .astraBase: return "Advanced model for difficult questions"
        case .astra62: return "Flagship reasoning for demanding tasks"
        case .astra63: return "Latest flagship for the hardest questions"
        }
    }

    var isProOnly: Bool { self != .luna }
    var planLabel: String { isProOnly ? "PRO" : "FREE" }
}
