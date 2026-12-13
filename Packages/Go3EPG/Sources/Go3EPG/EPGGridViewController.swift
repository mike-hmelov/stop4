#if canImport(SwiftUI) && canImport(UIKit)
import SwiftUI
import Go3Core
import Go3Models
import UIKit

/// Custom 2D EPG timeline layout: channel rows along Y and proportional time slots along X (`06-video-playback` / `LiveManager`).
public final class EPGGridLayout: UICollectionViewLayout {
    public let channelColumnWidth: CGFloat = 240
    public let headerHeight: CGFloat = 64
    public let rowHeight: CGFloat = 110
    public let rowSpacing: CGFloat = 10
    public let pixelsPerHour: CGFloat = 460

    public var channels: [Channel] = []
    public var programsByChannel: [Go3ID: [Program]] = [:]
    public var timelineStartMs: Int64 = 0
    public var timelineEndMs: Int64 = 0

    private var cachedAttributes: [UICollectionViewLayoutAttributes] = []
    private var contentWidth: CGFloat = 1920
    private var contentHeight: CGFloat = 800

    public override var collectionViewContentSize: CGSize {
        CGSize(width: contentWidth, height: contentHeight)
    }

    public override func prepare() {
        super.prepare()
        cachedAttributes.removeAll()

        let durationHours = max(1.0, Double(timelineEndMs - timelineStartMs) / 3_600_000.0)
        contentWidth = channelColumnWidth + CGFloat(durationHours) * pixelsPerHour
        contentHeight = headerHeight + CGFloat(channels.count) * (rowHeight + rowSpacing)

        for (rowIdx, channel) in channels.enumerated() {
            let y = headerHeight + CGFloat(rowIdx) * (rowHeight + rowSpacing)
            let channelPrograms = programsByChannel[channel.id] ?? []

            for (itemIdx, program) in channelPrograms.enumerated() {
                let clippedStart = max(timelineStartMs, program.sinceDateMs)
                let clippedEnd = min(timelineEndMs, program.tillDateMs)
                guard clippedEnd > clippedStart else { continue }

                let offsetHours = Double(clippedStart - timelineStartMs) / 3_600_000.0
                let spanHours = Double(clippedEnd - clippedStart) / 3_600_000.0

                let x = channelColumnWidth + CGFloat(offsetHours) * pixelsPerHour
                let width = max(80.0, CGFloat(spanHours) * pixelsPerHour - 6.0)

                let indexPath = IndexPath(item: itemIdx, section: rowIdx)
                let attrs = UICollectionViewLayoutAttributes(forCellWith: indexPath)
                attrs.frame = CGRect(x: x, y: y, width: width, height: rowHeight)
                cachedAttributes.append(attrs)
            }
        }
    }

    public override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        cachedAttributes.filter { $0.frame.intersects(rect) }
    }

    public override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        cachedAttributes.first { $0.indexPath == indexPath }
    }

    public override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        false
    }
}

public final class EPGProgramCell: UICollectionViewCell {
    static let reuseIdentifier = "EPGProgramCell"

    private let titleLabel = UILabel()
    private let timeLabel = UILabel()
    private let progressBar = UIProgressView(progressViewStyle: .default)

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = UIColor(white: 0.14, alpha: 1.0)
        contentView.layer.cornerRadius = 10
        contentView.clipsToBounds = true

        titleLabel.font = .systemFont(ofSize: 26, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.numberOfLines = 1

        timeLabel.font = .systemFont(ofSize: 20, weight: .regular)
        timeLabel.textColor = UIColor(white: 0.72, alpha: 1.0)

        progressBar.tintColor = UIColor(red: 0.94, green: 0.24, blue: 0.35, alpha: 1.0)
        progressBar.trackTintColor = UIColor(white: 0.28, alpha: 1.0)

        let stack = UIStackView(arrangedSubviews: [titleLabel, timeLabel, progressBar])
        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            stack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(with program: Program, noInfoText: String) {
        titleLabel.text = program.title ?? noInfoText
        timeLabel.text = String(program.since.dropFirst(11).prefix(5)) + " - " + String(program.till.dropFirst(11).prefix(5))
        progressBar.isHidden = !program.isCurrent
        progressBar.progress = Float(program.progress / 100.0)
        contentView.backgroundColor = program.isCurrent
            ? UIColor(red: 0.20, green: 0.14, blue: 0.19, alpha: 1.0)
            : UIColor(white: 0.14, alpha: 1.0)
    }

    public override func didUpdateFocus(in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator) {
        super.didUpdateFocus(in: context, with: coordinator)
        coordinator.addCoordinatedAnimations {
            if self.isFocused {
                self.transform = CGAffineTransform(scaleX: 1.04, y: 1.04)
                self.contentView.layer.borderWidth = 3
                self.contentView.layer.borderColor = UIColor.white.cgColor
            } else {
                self.transform = .identity
                self.contentView.layer.borderWidth = 0
            }
        }
    }
}

/// UIKit 2D `UICollectionViewController` delivering smooth Focus Engine movement across channels and time slots.
public final class EPGGridViewController: UICollectionViewController {
    private let layout = EPGGridLayout()
    private var channels: [Channel] = []
    private var programsByChannel: [Go3ID: [Program]] = [:]
    private var noInfoText: String = "—"
    private let onSelectProgram: (Channel, Program) -> Void

    public init(onSelectProgram: @escaping (Channel, Program) -> Void) {
        self.onSelectProgram = onSelectProgram
        super.init(collectionViewLayout: layout)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        collectionView.backgroundColor = .clear
        collectionView.remembersLastFocusedIndexPath = true
        collectionView.register(EPGProgramCell.self, forCellWithReuseIdentifier: EPGProgramCell.reuseIdentifier)
    }

    public func update(
        channels: [Channel],
        programsByChannel: [Go3ID: [Program]],
        timelineStartMs: Int64,
        timelineEndMs: Int64,
        noInfoText: String
    ) {
        self.channels = channels
        self.programsByChannel = programsByChannel
        self.noInfoText = noInfoText

        layout.channels = channels
        layout.programsByChannel = programsByChannel
        layout.timelineStartMs = timelineStartMs
        layout.timelineEndMs = timelineEndMs
        layout.invalidateLayout()
        collectionView.reloadData()
    }

    public override func numberOfSections(in collectionView: UICollectionView) -> Int {
        channels.count
    }

    public override func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        let cid = channels[section].id
        return programsByChannel[cid]?.count ?? 0
    }

    public override func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: EPGProgramCell.reuseIdentifier, for: indexPath) as? EPGProgramCell else {
            return UICollectionViewCell()
        }
        let cid = channels[indexPath.section].id
        if let prog = programsByChannel[cid]?[indexPath.item] {
            cell.configure(with: prog, noInfoText: noInfoText)
        }
        return cell
    }

    public override func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        let channel = channels[indexPath.section]
        if let program = programsByChannel[channel.id]?[indexPath.item] {
            onSelectProgram(channel, program)
        }
    }
}

/// SwiftUI bridge hosting `EPGGridViewController`.
public struct EPGGridView: UIViewControllerRepresentable {
    public let channels: [Channel]
    public let programsByChannel: [Go3ID: [Program]]
    public let timelineStartMs: Int64
    public let timelineEndMs: Int64
    public let noInfoText: String
    public let onSelectProgram: (Channel, Program) -> Void

    public init(
        channels: [Channel],
        programsByChannel: [Go3ID: [Program]],
        timelineStartMs: Int64,
        timelineEndMs: Int64,
        noInfoText: String = "Programma",
        onSelectProgram: @escaping (Channel, Program) -> Void
    ) {
        self.channels = channels
        self.programsByChannel = programsByChannel
        self.timelineStartMs = timelineStartMs
        self.timelineEndMs = timelineEndMs
        self.noInfoText = noInfoText
        self.onSelectProgram = onSelectProgram
    }

    public func makeUIViewController(context: Context) -> EPGGridViewController {
        let controller = EPGGridViewController(onSelectProgram: onSelectProgram)
        controller.update(
            channels: channels,
            programsByChannel: programsByChannel,
            timelineStartMs: timelineStartMs,
            timelineEndMs: timelineEndMs,
            noInfoText: noInfoText
        )
        return controller
    }

    public func updateUIViewController(_ uiViewController: EPGGridViewController, context: Context) {
        uiViewController.update(
            channels: channels,
            programsByChannel: programsByChannel,
            timelineStartMs: timelineStartMs,
            timelineEndMs: timelineEndMs,
            noInfoText: noInfoText
        )
    }
}
#endif
