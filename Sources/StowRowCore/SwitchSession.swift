import Foundation

public enum VisibilityIssue: Error, Equatable {
    case access, timedOut, conflict, rejected, journal, recoveryRequired
}

public struct SwitchState: Equatable {
    public let allowed: [String: Bool]
    public let owned: Set<String>
    public var unresolved: Set<String> { owned.subtracting(allowed.keys) }

    public init(allowed: [String: Bool], owned: Set<String>) {
        self.allowed = allowed
        self.owned = owned
    }
}

public protocol SwitchStorage {
    func read() throws -> MenuBarSwitches
    func write(_ updated: MenuBarSwitches) throws
    func record(_ originals: [String: Bool]) throws
    func recorded() throws -> [String: Bool]
}

public extension SwitchStorage {
    func inspect() throws -> SwitchState {
        try SwitchState(allowed: read().states, owned: Set(recorded().keys))
    }

    // nil means recovery. An ordinary layout change may never discard a missing switch.
    @discardableResult
    func apply(hiding selection: Set<String>?, showing visible: Set<String> = []) throws -> SwitchState {
        let previous = try recorded()
        var snapshot = try read()
        let states = snapshot.states
        let missing = Set(previous.keys).subtracting(states.keys)
        let hidden = selection ?? []
        if selection != nil && !missing.isEmpty { throw VisibilityIssue.recoveryRequired }
        guard hidden.isDisjoint(with: visible), hidden.union(visible).isSubset(of: states.keys),
              selection != nil || visible.isEmpty else { throw VisibilityIssue.conflict }

        // Restore switches leaving the layout, then apply explicit choices in either direction.
        var targets = previous.filter { states[$0.key] != nil }
        for id in hidden { targets[id] = false }
        for id in visible { targets[id] = true }
        let changes = targets.filter { states[$0.key] != $0.value }
        let hiding = Set(changes.keys.filter { changes[$0] == false })
        let showing = Set(changes.keys).subtracting(hiding)
        var pending = previous
        for id in changes.keys where pending[id] == nil { pending[id] = states[id] }
        if pending != previous { try record(pending) }

        var result = states
        if !changes.isEmpty {
            snapshot.setAllowed(false, for: hiding)
            snapshot.setAllowed(true, for: showing)
            do {
                try write(snapshot)
            } catch VisibilityIssue.conflict {
                if pending != previous { try record(previous) }
                throw VisibilityIssue.conflict
            } catch {
                if selection != nil { try rollBack(hiding: hiding, showing: showing, previous: previous) }
                throw error
            }
            do {
                result = try read().states
                guard targets.allSatisfy({ result[$0.key] == $0.value }) else {
                    if selection == nil { try record(previous.filter { result[$0.key] != $0.value }) }
                    throw VisibilityIssue.rejected
                }
            } catch {
                if selection != nil { try rollBack(hiding: hiding, showing: showing, previous: previous) }
                throw error
            }
        }
        let next = pending.filter { result[$0.key] != $0.value }
        if next != pending {
            do { try record(next) }
            catch {
                if selection != nil { try rollBack(hiding: hiding, showing: showing, previous: previous) }
                throw error
            }
        }
        return SwitchState(allowed: result, owned: Set(next.keys))
    }

    private func rollBack(hiding: Set<String>, showing: Set<String>, previous: [String: Bool]) throws {
        var current = try read()
        var states = current.states
        let undoHide = hiding.filter { states[$0] == false }
        let undoShow = showing.filter { states[$0] == true }
        if !undoHide.isEmpty || !undoShow.isEmpty {
            current.setAllowed(true, for: undoHide)
            current.setAllowed(false, for: undoShow)
            try write(current)
            states = try read().states
        }
        guard hiding.allSatisfy({ states[$0] == true }),
              showing.allSatisfy({ states[$0] == false }) else { throw VisibilityIssue.recoveryRequired }
        try record(previous)
    }
}
