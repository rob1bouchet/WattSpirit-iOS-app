//
//  PatternWriter.swift
//  WattSpiritiOS
//

import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Turns measured findings into a short summary with Apple's on-device model.
/// The model only words the findings. It never calculates or forecasts.
enum PatternWriter {
    static func summary(of findings: [String]) async -> String? {
        #if canImport(FoundationModels)
        guard #available(iOS 26, macOS 26, visionOS 26, *), findings.count >= 2 else { return nil }
        let model = SystemLanguageModel.default
        guard case .available = model.availability, model.supportsLocale() else { return nil }

        let session = LanguageModelSession(instructions: """
            You summarize a home's electricity use for the person who lives there. \
            Use only the measurements given. Connect the ones that explain each other. \
            Write two short, plain sentences in the language of the measurements. Copy numbers exactly. No advice, lists or greetings.
            """)
        let prompt = "Measurements:\n" + findings.map { "- \($0)" }.joined(separator: "\n")
        guard let text = try? await session.respond(to: prompt).content
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty,
              numbers(in: text).isSubset(of: numbers(in: prompt)) else { return nil }
        return text
        #else
        return nil
        #endif
    }

    /// Used to reject a summary containing a figure that was never measured.
    static func numbers(in text: String) -> Set<String> {
        Set(text.matches(of: /\d+(?:[.,:]\d+)*/).map { String($0.output) })
    }
}
