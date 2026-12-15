import SwiftUI

// MARK: - Disable OTA: Before / After

struct DisableOTABeforeAfterView: View {
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            IconPackPhoneSlot(assetName: "DisableOTABefore", labelKey: "Before", showDynamicIslandPill: false)
            IconPackPhoneSlot(assetName: "DisableOTAAfter", labelKey: "After")
        }
    }
}
