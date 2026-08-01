import Foundation

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// SF Symbol safety net. The vocabulary's `icon` values were machine-mapped from
/// Material icon names, so a handful may not resolve to a real SF Symbol on this
/// OS. Fall back to a placeholder rather than render a blank.
enum SymbolHelper {
    static let fallback = "questionmark.circle"

    static func exists(_ name: String) -> Bool {
        #if canImport(UIKit)
        return UIImage(systemName: name) != nil
        #elseif canImport(AppKit)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
        #else
        return true
        #endif
    }

    /// Returns `name` if it resolves to a symbol, otherwise the fallback.
    static func resolve(_ name: String) -> String {
        exists(name) ? name : fallback
    }
}
