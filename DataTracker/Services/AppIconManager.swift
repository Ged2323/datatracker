import UIKit

struct AppIconManager {

    // Icon names match PNG filenames added directly to the app bundle target
    // (not Assets.xcassets) and declared in Info.plist under:
    // CFBundleIcons > CFBundleAlternateIcons > [name] > CFBundleIconFiles
    private static func iconName(for percent: Double) -> String? {
        switch percent {
        case ..<0.20: return nil                    // tier1-empty (primary in Assets.xcassets)
        case ..<0.50: return "tier2-low-1024"
        case ..<0.75: return "tier3-mid-1024"
        case ..<0.90: return "tier4-high-1024"
        default:      return "tier5-capped-1024"
        }
    }

    @MainActor
    static func update(for plan: DataPlan) {
        guard UIApplication.shared.supportsAlternateIcons else { return }
        let target = iconName(for: plan.percentUsed)
        guard UIApplication.shared.alternateIconName != target else { return }
        UIApplication.shared.setAlternateIconName(target) { _ in }
    }
}
