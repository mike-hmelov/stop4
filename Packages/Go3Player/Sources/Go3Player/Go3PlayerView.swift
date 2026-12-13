#if canImport(AVKit) && canImport(SwiftUI) && canImport(UIKit)
@preconcurrency import AVKit
import Go3Core
import Go3Models
import SwiftUI
import UIKit

/// Native tvOS `AVPlayerViewController` wrapper with contextual Skip Intro/Recap/Up-Next actions and PiP support.
public struct Go3PlayerView: View {
    @Bindable var controller: Go3PlayerController
    let i18n: I18nService
    let onClose: () -> Void

    public init(controller: Go3PlayerController, i18n: I18nService, onClose: @escaping () -> Void) {
        self.controller = controller
        self.i18n = i18n
        self.onClose = onClose
    }

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let avPlayer = controller.player {
                AVPlayerViewControllerRepresentable(
                    player: avPlayer,
                    contextualActions: buildContextualActions()
                )
                .ignoresSafeArea()
            } else if let errorCode = controller.state.errorCode {
                VStack(spacing: 24) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(Go3Theme.accentPrimary)
                    Text(errorCode.rawValue)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Button(i18n.translate("common.back")) {
                        onClose()
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                ProgressView(i18n.translate("common.loading"))
                    .tint(.white)
                    .foregroundStyle(.white)
            }
        }
        .onExitCommand {
            Task {
                await controller.stop()
                onClose()
            }
        }
    }

    private func buildContextualActions() -> [UIAction] {
        var actions: [UIAction] = []
        if controller.state.isSkipIntroVisible {
            actions.append(UIAction(title: i18n.translate("player.skipIntro")) { _ in
                Task { @MainActor in controller.skipIntro() }
            })
        }
        if controller.state.isSkipRecapVisible {
            actions.append(UIAction(title: i18n.translate("player.skipRecap")) { _ in
                Task { @MainActor in controller.skipRecap() }
            })
        }
        if controller.state.isNextEpisodeVisible {
            actions.append(UIAction(title: i18n.translate("player.nextEpisode")) { _ in
                Task { @MainActor in controller.triggerNextEpisode() }
            })
        }
        return actions
    }
}

private struct AVPlayerViewControllerRepresentable: UIViewControllerRepresentable {
    let player: AVPlayer
    let contextualActions: [UIAction]

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let vc = AVPlayerViewController()
        vc.player = player
        vc.allowsPictureInPicturePlayback = true
        vc.contextualActions = contextualActions
        return vc
    }

    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        if uiViewController.player !== player {
            uiViewController.player = player
        }
        uiViewController.contextualActions = contextualActions
    }
}
#endif
