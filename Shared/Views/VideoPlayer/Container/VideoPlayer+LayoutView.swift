//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import UIKit

extension VideoPlayer {

    final class LayoutView: UIView {

        /// The active division regions crossing this view (half open).
        private var divisions: [VideoPlayerFoldLayout.Division] = [] {
            didSet {
                if divisions != oldValue {
                    setNeedsLayout()
                }
            }
        }

        private var pendingUpdate: DispatchWorkItem?
        private var hingeIsPartiallyOpen = false

        var foldLayout: VideoPlayerFoldLayout {
            VideoPlayerFoldLayout.make(bounds: bounds, divisions: divisions)
        }

        override init(frame: CGRect) {
            super.init(frame: frame)
            observeHinge()
        }

        required init?(coder: NSCoder) {
            super.init(coder: coder)
            observeHinge()
        }

        private func observeHinge() {
            #if os(iOS)
            if #available(iOS 27.1, *) {
                // A hinge change does not always cause a layout pass, so read
                // the active division region when the hinge reports a change.
                let interaction = UIHingeInteraction { [weak self] _, update in
                    guard let self else { return }

                    self.hingeIsPartiallyOpen = update.hinge?.status == .partiallyOpen
                    self.hingeDidChange()
                }
                addInteraction(interaction)
            }
            #endif
        }

        private func hingeDidChange() {
            readDivisions()
            setNeedsLayout()
            // The reserved region can settle a run loop after the hinge
            // update; read it again once the transition has finished.
            pendingUpdate?.cancel()
            let work = DispatchWorkItem { [weak self] in
                self?.readDivisions()
                self?.setNeedsLayout()
            }
            pendingUpdate = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
        }

        deinit {
            pendingUpdate?.cancel()
        }

        private func readDivisions() {
            #if os(iOS)
            if #available(iOS 27.1, *) {
                let regions = reservedRegions(kind: .division, options: .includeInactive)
                let region = regions.first(where: \.isActive) ?? (hingeIsPartiallyOpen ? regions.first : nil)
                divisions = region.map { [VideoPlayerFoldLayout.Division(frame: $0.frame, isActive: true)] } ?? []
            }
            #endif
        }

        override func updateConstraints() {
            readDivisions()
            super.updateConstraints()
        }

        override func layoutSubviews() {
            readDivisions()
            super.layoutSubviews()
        }
    }
}
