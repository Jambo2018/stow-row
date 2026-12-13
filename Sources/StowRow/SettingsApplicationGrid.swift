import AppKit
import StowRowCore
import SwiftUI

struct SettingsApplicationGrid: NSViewRepresentable {
    let title: String
    let apps: [SettingsApplication]
    let group: StowRowCore.Group
    let groups: [StowRowCore.Group]
    let language: Language
    let reveal: (String) -> Void
    let move: (String, StowRowCore.Group) -> Bool

    private static let dragType = NSPasteboard.PasteboardType("io.github.jambo2018.stowrow.application")
    private static let tileIdentifier = NSUserInterfaceItemIdentifier("applicationIcon")

    private static let iconSide: CGFloat = 42
    private static let iconSpacing: CGFloat = 6
    private static let gridInset: CGFloat = 10

    static func preferredHeight(appCount: Int, width: CGFloat) -> CGFloat {
        let columns = max(1, Int((width - 2 * gridInset + iconSpacing) / (iconSide + iconSpacing)))
        let rows = max(1, (appCount + columns - 1) / columns)
        return 2 * gridInset + CGFloat(rows) * iconSide + CGFloat(rows - 1) * iconSpacing
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let layout = GridLayout()
        layout.itemSize = NSSize(width: Self.iconSide, height: Self.iconSide)
        layout.minimumInteritemSpacing = Self.iconSpacing
        layout.minimumLineSpacing = Self.iconSpacing
        layout.sectionInset = NSEdgeInsets(top: Self.gridInset, left: Self.gridInset,
                                           bottom: Self.gridInset, right: Self.gridInset)

        let grid = ApplicationGrid()
        grid.collectionViewLayout = layout
        grid.dataSource = context.coordinator
        grid.delegate = context.coordinator
        grid.itemMenu = { [weak coordinator = context.coordinator] in coordinator?.menu(for: $0) }
        grid.itemName = { [weak coordinator = context.coordinator] in coordinator?.name(for: $0) }
        grid.backgroundColors = [.clear]
        grid.isSelectable = true
        grid.autoresizingMask = [.width]
        grid.register(ApplicationIcon.self, forItemWithIdentifier: Self.tileIdentifier)
        grid.registerForDraggedTypes([Self.dragType])
        grid.setDraggingSourceOperationMask(.move, forLocal: true)
        grid.setDraggingSourceOperationMask([], forLocal: false)

        let scroll = NameScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = grid
        scroll.installNameBubble()
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.grid = self
        (scroll as? NameScrollView)?.hideName()
        let grid = scroll.documentView as? NSCollectionView
        grid?.setAccessibilityLabel(title)
        grid?.reloadData()
    }

    private final class GridLayout: NSCollectionViewFlowLayout {
        override var collectionViewContentSize: NSSize {
            var size = super.collectionViewContentSize
            if let viewport = collectionView?.enclosingScrollView?.contentSize {
                size.width = viewport.width
                size.height = max(size.height, viewport.height)
            }
            return size
        }
    }

    final class Panel: NSPanel {
        fileprivate let applicationGrids = NSHashTable<ApplicationGrid>.weakObjects()
        private var outsideClickMonitor: Any?

        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { false }

        func present() {
            makeKeyAndOrderFront(nil)
            orderFrontRegardless()
            if outsideClickMonitor == nil {
                outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
                    matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
                ) { [weak self] _ in
                    self?.dismissIfClickedOutside(at: NSEvent.mouseLocation)
                }
            }
        }

        func dismissIfClickedOutside(at point: NSPoint) {
            if isVisible, attachedSheet == nil, !frame.contains(point) {
                orderOut(nil)
            }
        }

        override func orderOut(_ sender: Any?) {
            if let outsideClickMonitor {
                NSEvent.removeMonitor(outsideClickMonitor)
                self.outsideClickMonitor = nil
            }
            super.orderOut(sender)
        }

        override func cancelOperation(_ sender: Any?) {
            if attachedSheet == nil { orderOut(sender) }
        }

        override func sendEvent(_ event: NSEvent) {
            if event.type == .keyDown, event.charactersIgnoringModifiers == "\u{1B}", attachedSheet == nil {
                cancelOperation(nil)
                return
            }
            if event.type == .mouseMoved {
                for grid in applicationGrids.allObjects where grid.window === self {
                    grid.showName(for: event)
                }
            }
            super.sendEvent(event)
        }
    }

    fileprivate final class ApplicationGrid: NSCollectionView {
        var itemMenu: ((Int) -> NSMenu?)?
        var itemName: ((Int) -> String?)?
        private var hoverArea: NSTrackingArea?
        private var nameScrollView: NameScrollView? { enclosingScrollView as? NameScrollView }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            (window as? Panel)?.applicationGrids.add(self)
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let hoverArea { removeTrackingArea(hoverArea) }
            let area = NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                owner: self, userInfo: nil
            )
            addTrackingArea(area)
            hoverArea = area
        }

        override func mouseEntered(with event: NSEvent) {
            if event.trackingArea === hoverArea { showName(for: event) }
            else { super.mouseEntered(with: event) }
        }

        override func mouseExited(with event: NSEvent) {
            if event.trackingArea === hoverArea { nameScrollView?.hideName() }
            else { super.mouseExited(with: event) }
        }

        override func mouseDown(with event: NSEvent) {
            nameScrollView?.hideName()
            super.mouseDown(with: event)
        }

        func showName(for event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            guard visibleRect.contains(point), let indexPath = indexPathForItem(at: point),
                  let name = itemName?(indexPath.item), let tile = item(at: indexPath)?.view else {
                nameScrollView?.hideName()
                return
            }
            nameScrollView?.showName(name, nextTo: tile)
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            nameScrollView?.hideName()
            let point = convert(event.locationInWindow, from: nil)
            guard let indexPath = indexPathForItem(at: point) else { return nil }
            return itemMenu?(indexPath.item)
        }
    }

    private final class NameScrollView: NSScrollView {
        // Draw the name in the panel so it also works without activating StowRow.
        private final class NameLabel: NSTextField {
            override var allowsVibrancy: Bool { false }
        }

        private final class NameBubble: NSView {
            override func hitTest(_ point: NSPoint) -> NSView? { nil }
        }

        private let nameBubble = NameBubble()
        private let nameLabel = NameLabel(labelWithString: "")
        private let horizontalPadding: CGFloat = 6
        private let verticalPadding: CGFloat = 3

        func installNameBubble() {
            nameLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            nameLabel.alignment = .center
            nameLabel.lineBreakMode = .byTruncatingTail
            nameLabel.setAccessibilityElement(false)
            nameBubble.wantsLayer = true
            nameBubble.layer?.cornerRadius = 5
            nameBubble.layer?.borderWidth = 1
            nameBubble.isHidden = true
            nameBubble.addSubview(nameLabel)
            addSubview(nameBubble, positioned: .above, relativeTo: nil)
            updateColors()
        }

        override func viewDidChangeEffectiveAppearance() {
            super.viewDidChangeEffectiveAppearance()
            updateColors()
        }

        private func updateColors() {
            // Layer colors are fixed when assigned. Resolve them with the panel's appearance.
            effectiveAppearance.performAsCurrentDrawingAppearance {
                nameLabel.textColor = NSColor(cgColor: NSColor.labelColor.cgColor) ?? .labelColor
                nameBubble.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
                nameBubble.layer?.borderColor = NSColor.separatorColor.cgColor
            }
        }

        override func reflectScrolledClipView(_ clipView: NSClipView) {
            super.reflectScrolledClipView(clipView)
            hideName()
        }

        func hideName() {
            nameBubble.isHidden = true
        }

        func showName(_ name: String, nextTo tile: NSView) {
            let tileFrame = convert(tile.bounds, from: tile)
            let viewport = convert(contentView.bounds, from: contentView).insetBy(dx: 4, dy: 4)
            let horizontalInsets = 2 * horizontalPadding
            let verticalInsets = 2 * verticalPadding
            guard viewport.width > horizontalInsets, viewport.height > verticalInsets else {
                hideName()
                return
            }

            nameLabel.stringValue = name
            let size = nameLabel.intrinsicContentSize
            let width = min(ceil(size.width) + horizontalInsets, viewport.width)
            let height = min(ceil(size.height) + verticalInsets, viewport.height)
            let x = min(max(tileFrame.midX - width / 2, viewport.minX), viewport.maxX - width)
            let below = isFlipped ? tileFrame.maxY + 3 : tileFrame.minY - height - 3
            let above = isFlipped ? tileFrame.minY - height - 3 : tileFrame.maxY + 3
            let maxY = viewport.maxY - height
            let y = below >= viewport.minY && below <= maxY ? below : above
            nameBubble.frame = NSRect(x: x, y: min(max(y, viewport.minY), maxY), width: width, height: height)
            // The centered field already has text insets. Keep the full width for CJK glyphs.
            nameLabel.frame = nameBubble.bounds.insetBy(dx: 0, dy: verticalPadding)
            nameBubble.isHidden = false
        }
    }

    private final class ApplicationIcon: NSCollectionViewItem {
        override func loadView() {
            let tile = NSView()
            tile.wantsLayer = true
            tile.layer?.cornerRadius = 8
            tile.setAccessibilityElement(true)
            tile.setAccessibilityRole(.image)

            let icon = NSImageView()
            icon.translatesAutoresizingMaskIntoConstraints = false
            icon.imageScaling = .scaleProportionallyUpOrDown
            icon.setAccessibilityElement(false)
            tile.addSubview(icon)
            NSLayoutConstraint.activate([
                icon.widthAnchor.constraint(equalToConstant: 28),
                icon.heightAnchor.constraint(equalToConstant: 28),
                icon.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
                icon.centerYAnchor.constraint(equalTo: tile.centerYAnchor)
            ])
            view = tile
            imageView = icon
        }

        override var isSelected: Bool {
            didSet {
                view.layer?.backgroundColor = isSelected ? NSColor.selectedContentBackgroundColor.withAlphaComponent(0.28).cgColor : nil
            }
        }

        func configure(_ app: SettingsApplication, language: Language, actions: [NSAccessibilityCustomAction]) {
            imageView?.image = app.icon ?? NSImage(systemSymbolName: "app", accessibilityDescription: nil)
            imageView?.alphaValue = CGFloat(app.iconOpacity)
            view.setAccessibilityLabel(app.name)
            view.setAccessibilityValue(app.detail(language))
            view.setAccessibilityCustomActions(actions)
        }
    }

    final class Coordinator: NSObject, NSCollectionViewDataSource, NSCollectionViewDelegate {
        var grid: SettingsApplicationGrid

        init(_ grid: SettingsApplicationGrid) { self.grid = grid }

        func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int {
            grid.apps.count
        }

        func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt indexPath: IndexPath) -> NSCollectionViewItem {
            let icon = collectionView.makeItem(withIdentifier: SettingsApplicationGrid.tileIdentifier, for: indexPath)
            let app = grid.apps[indexPath.item]
            let actions = targets(for: app).map { group in
                NSAccessibilityCustomAction(name: title(for: group)) { [weak self] in
                    self?.grid.move(app.id, group) ?? false
                }
            }
            (icon as? ApplicationIcon)?.configure(app, language: grid.language, actions: actions)
            return icon
        }

        func collectionView(_ collectionView: NSCollectionView, pasteboardWriterForItemAt indexPath: IndexPath) -> (any NSPasteboardWriting)? {
            let app = grid.apps[indexPath.item]
            let item = NSPasteboardItem()
            item.setString(app.id, forType: SettingsApplicationGrid.dragType)
            return item
        }

        func collectionView(_ collectionView: NSCollectionView, validateDrop info: any NSDraggingInfo,
                            proposedIndexPath: AutoreleasingUnsafeMutablePointer<NSIndexPath>,
                            dropOperation: UnsafeMutablePointer<NSCollectionView.DropOperation>) -> NSDragOperation {
            guard draggedIdentifier(from: info, into: collectionView) != nil else { return [] }
            proposedIndexPath.pointee = NSIndexPath(forItem: grid.apps.count, inSection: 0)
            dropOperation.pointee = .before
            return .move
        }

        func collectionView(_ collectionView: NSCollectionView, acceptDrop info: any NSDraggingInfo,
                            indexPath: IndexPath, dropOperation: NSCollectionView.DropOperation) -> Bool {
            guard let id = draggedIdentifier(from: info, into: collectionView) else { return false }
            return grid.move(id, grid.group)
        }

        private func draggedIdentifier(from info: any NSDraggingInfo, into collectionView: NSCollectionView) -> String? {
            guard let source = info.draggingSource as? ApplicationGrid, source !== collectionView,
                  source.window === collectionView.window else { return nil }
            return info.draggingPasteboard.string(forType: SettingsApplicationGrid.dragType)
        }

        func name(for index: Int) -> String? {
            guard grid.apps.indices.contains(index) else { return nil }
            return grid.apps[index].name
        }

        private func targets(for app: SettingsApplication) -> [StowRowCore.Group] {
            grid.groups.filter(app.canAssign)
        }

        private func title(for group: StowRowCore.Group) -> String {
            grid.language.string("Set to ", "设为") + group.title(grid.language)
        }

        func menu(for index: Int) -> NSMenu? {
            guard grid.apps.indices.contains(index) else { return nil }
            let app = grid.apps[index]
            let menu = NSMenu()
            let header = app.detail(grid.language).map { "\(app.name) · \($0)" } ?? app.name
            menu.addItem(withTitle: header, action: nil, keyEquivalent: "")
            if app.canReveal {
                let item = menu.addItem(withTitle: grid.language.string("Show temporarily", "临时显示"),
                                        action: #selector(revealFromMenu(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = app.id
            }
            for group in targets(for: app) {
                let item = menu.addItem(withTitle: title(for: group), action: #selector(moveFromMenu(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = (app.id, group)
            }
            return menu
        }

        @objc private func revealFromMenu(_ item: NSMenuItem) {
            guard let id = item.representedObject as? String else { return }
            grid.reveal(id)
        }

        @objc private func moveFromMenu(_ item: NSMenuItem) {
            guard let (id, group) = item.representedObject as? (String, StowRowCore.Group) else { return }
            _ = grid.move(id, group)
        }
    }
}
