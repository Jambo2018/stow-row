import AppKit
import StowRowCore
import SwiftUI

struct SettingsApplicationGrid: NSViewRepresentable {
    let title: String
    let apps: [SettingsApplication]
    let group: StowRowCore.Group
    let otherGroup: StowRowCore.Group
    let moveLabel: String
    let disabledLabel: String
    let move: (String, StowRowCore.Group) -> Bool

    private static let dragType = NSPasteboard.PasteboardType("io.github.jambo2018.stowrow.application")
    private static let tileIdentifier = NSUserInterfaceItemIdentifier("applicationIcon")

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let layout = GridLayout()
        layout.itemSize = NSSize(width: 42, height: 42)
        layout.minimumInteritemSpacing = 6
        layout.minimumLineSpacing = 6
        layout.sectionInset = NSEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)

        let grid = ApplicationGrid()
        grid.collectionViewLayout = layout
        grid.dataSource = context.coordinator
        grid.delegate = context.coordinator
        grid.itemMenu = { [weak coordinator = context.coordinator] in coordinator?.menu(for: $0) }
        grid.backgroundColors = [.clear]
        grid.isSelectable = true
        grid.autoresizingMask = [.width]
        grid.register(ApplicationIcon.self, forItemWithIdentifier: Self.tileIdentifier)
        grid.registerForDraggedTypes([Self.dragType])
        grid.setDraggingSourceOperationMask(.move, forLocal: true)
        grid.setDraggingSourceOperationMask([], forLocal: false)

        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = grid
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.grid = self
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

    private final class ApplicationGrid: NSCollectionView {
        var itemMenu: ((Int) -> NSMenu?)?

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func menu(for event: NSEvent) -> NSMenu? {
            let point = convert(event.locationInWindow, from: nil)
            guard let indexPath = indexPathForItem(at: point) else { return nil }
            return itemMenu?(indexPath.item)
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

        func configure(_ app: SettingsApplication, disabledLabel: String, moveLabel: String, move: @escaping () -> Bool) {
            imageView?.image = app.icon ?? NSImage(systemSymbolName: "app", accessibilityDescription: nil)
            imageView?.alphaValue = app.isDisabledInSystemSettings ? 0.45 : 1
            view.toolTip = app.isDisabledInSystemSettings ? "\(app.name)\n\(disabledLabel)" : app.name
            view.setAccessibilityLabel(app.name)
            view.setAccessibilityValue(app.isDisabledInSystemSettings ? disabledLabel : nil)
            view.setAccessibilityCustomActions([NSAccessibilityCustomAction(name: moveLabel, handler: move)])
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
            (icon as? ApplicationIcon)?.configure(app, disabledLabel: grid.disabledLabel, moveLabel: grid.moveLabel) { [weak self] in
                guard let self else { return false }
                return self.grid.move(app.id, self.grid.otherGroup)
            }
            return icon
        }

        func collectionView(_ collectionView: NSCollectionView, pasteboardWriterForItemAt indexPath: IndexPath) -> (any NSPasteboardWriting)? {
            let item = NSPasteboardItem()
            item.setString(grid.apps[indexPath.item].id, forType: SettingsApplicationGrid.dragType)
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

        func menu(for index: Int) -> NSMenu? {
            guard grid.apps.indices.contains(index) else { return nil }
            let menu = NSMenu()
            let item = NSMenuItem(title: grid.moveLabel, action: #selector(moveFromMenu(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = grid.apps[index].id
            menu.addItem(item)
            return menu
        }

        @objc private func moveFromMenu(_ item: NSMenuItem) {
            guard let id = item.representedObject as? String else { return }
            _ = grid.move(id, grid.otherGroup)
        }
    }
}
