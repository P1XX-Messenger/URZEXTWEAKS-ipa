import Foundation
import SwiftUI
import Combine

// MARK: - Disable OTA — partial-restore menu

// MARK: - Disable OTA menu

/// Normal feature: NO high-risk label, NO free-use limit,
/// NO premium gate (user order). Gated only by the photo/video
/// backup on iOS 27. The engine writes the whole daemon dict
/// (OTA labels on, remembered thermal selection kept) — there
/// is no per-feature state backup any more. No method line in
/// the menu (the credit + license stay in License & Credits).
/// The device does NOT reboot: after success the user restarts
/// manually, same as every other partial restore in this app.
struct DisableOTAView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @StateObject private var lockStore = WSFeatureLockStore()

    var body: some View {
        WTGlassPage {
            // Plain info card — deliberately WITHOUT the
            // HIGH RISK badge ThermalDIWarningCard carries.
            WTSectionCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text(wtLang.tr("Stops your iPhone from finding and downloading new iOS software updates."))
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("The OTA update service daemons are disabled, so the iPhone never checks for updates. Your thermal setting is kept when this applies."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("Supports iOS 17.0 to iOS 27.3 developer beta 1."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("This feature uses a partial restore. Your iPhone needs a pairing file and a VPN tunnel (from your VPN app)."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("Find My must be turned off to use this feature."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("TURN OFF ENCRYPT BACKUP WITH ITUNES & TURN OFF FIND MY"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.yellow)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("Only normal iPhones can use this feature"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if ThermalDILock.iosMajor == 27 {
                        Divider()
                        Text(wtLang.tr("IOS 27 WILL DELETE YOUR PHOTOS AND VIDEOS. MAKE SURE YOU HAVE BACKED UP IN THE BACKUP PHOTOS AND VIDEOS MENU."))
                            .font(.subheadline.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(wtLang.tr("ON IOS 27 YOUR IPHONE WILL ENTER A GREY LOCK SCREEN. SWIPE UP, ENTER YOUR PASSCODE, AND YOUR IPHONE WILL ENTER RESTORE MODE AS SHOWN IN THE PICTURE."))
                            .font(.subheadline.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Divider()
                        Text(wtLang.tr("On iOS 17, iOS 18 and iOS 26 you do not need to back up your photos and videos."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(wtLang.tr("Photo backup is only required on iOS 27."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .wtMenuTopDropIn()

            DisableOTABeforeAfterView()

            if WSFeatureLock.requiresPhotoBackup {
                WTSectionCard {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Image(systemName: lockStore.unlocked ? "lock.open.fill" : "lock.fill")
                                .foregroundStyle(lockStore.unlocked ? .green : .red)
                            Text(lockStore.unlocked
                                 ? wtLang.tr("Unlocked")
                                 : wtLang.tr("Disable OTA is locked"))
                                .font(.subheadline.weight(.semibold))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
            }
            // The photo box shows on iOS 27: Apply needs a photo/video
            // backup first (the manual local backup — the partial
            // restore itself touches no media).
            WSPhotoBackupBoxView(lockStore: lockStore)

            WTSectionCard {
                // New engine (PartialRestore26): writes the whole
                // daemon dict (OTA labels on, remembered thermal
                // kept); an absent file builds from empty.
                PartialRestoreApplySection(
                    feature: nil,
                    alertTitleKey: "Disable OTA",
                    makeWSFeature: { WSBlockOTAFeature() }
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .disabled(!lockStore.unlocked)
            }
        }
        .navigationTitle(wtLang.tr("Disable OTA"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { lockStore.refresh() }
    }
}
