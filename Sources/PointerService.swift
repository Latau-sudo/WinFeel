import AppKit
import Foundation
import IOKit
import IOKit.hidsystem
import OSLog

/// Applies the Windows acceleration table to every external mouse's HID service.
///
/// hidd's IOHIDPointerScrollFilter evaluates the table once per raw HID report, in the same place
/// macOS normally applies its own pointer curve. This is why the result is smooth and why neither
/// Accessibility permission nor a background event tap is needed for the pointer.
///
/// Each mouse is backed up inside its own HID service before any write. That lets the next launch
/// (or another user session) undo a previous run even if WinFeel crashed. Pausing, quitting and
/// logging out restore the originals.
@MainActor
final class PointerService {
    private(set) var mice: [ConnectedMouse] = []
    var onMiceChange: (([ConnectedMouse]) -> Void)?

    private var settings = AppSettings()
    private var settingsEnabled = false
    private var sessionActive = true
    private var driven: [UInt64: (originals: Originals, mouse: ConnectedMouse)] = [:]
    private var series = 0
    private var notifyPort: IONotificationPortRef?
    private var observers: [NSObjectProtocol] = []

    init() {
        installIOKitNotifications()
        installSessionObservers()
    }

    // MARK: Public control

    func apply(_ settings: AppSettings) {
        self.settings = settings
        rescanSoon()
    }

    func restoreAll() {
        series += 1
        var remaining = driven
        if let lookup = Self.serviceLookup() {
            for (id, entry) in driven {
                if let service = lookup(id), Self.isExternalMouse(service) {
                    if Self.restore(service, entry.originals) {
                        remaining[id] = nil
                    }
                }
            }
        }
        driven = remaining
        publishMice()
    }

    func shutdown() {
        series += 1
        restoreAll()
    }

    // MARK: Notifications

    private func installIOKitNotifications() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        notifyPort = port
        IONotificationPortSetDispatchQueue(port, .main)
        let context = Unmanaged.passUnretained(self).toOpaque()
        for kind in [kIOFirstMatchNotification, kIOTerminatedNotification] {
            var iterator: io_iterator_t = 0
            let result = IOServiceAddMatchingNotification(
                port, kind, Self.mouseMatching(), { context, iterator in
                    PointerService.drain(iterator)
                    guard let context else { return }
                    let service = Unmanaged<PointerService>.fromOpaque(context).takeUnretainedValue()
                    Task { @MainActor in service.rescanSoon() }
                }, context, &iterator)
            if result == KERN_SUCCESS {
                Self.drain(iterator)
            }
        }
    }

    private func installSessionObservers() {
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.rescanSoon() }
        })
        observers.append(center.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.sessionActive = false
                self?.restoreAll()
            }
        })
        observers.append(center.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.sessionActive = true
                self?.rescanSoon()
            }
        })
    }

    // MARK: Rescan

    /// A USB mouse appears in IOKit before hidd has built its filter; waking mice return one by one.
    /// Five idempotent passes cover those cases. Between bursts WinFeel does no pointer work at all.
    private func rescanSoon() {
        series += 1
        let current = series
        for delay in [0.0, 0.25, 0.75, 1.5, 2.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.series == current else { return }
                self.rescan()
            }
        }
    }

    private func rescan() {
        guard sessionActive, let lookup = Self.serviceLookup(), let ids = Self.mouseServiceIDs() else { return }
        let wanted = settings.enabled && settings.pointer.enabled
        driven = driven.filter { ids.contains($0.key) }

        for id in ids {
            guard let service = lookup(id), Self.isExternalMouse(service) else { continue }
            let previous = driven[id]

            // Clean up after a crashed or force-quit run before deciding what this session wants.
            if previous == nil, let leftover = Originals(leftOn: service), !Self.restore(service, leftover) {
                driven[id] = (leftover, Self.connectedMouse(service))
                continue
            }

            guard wanted else {
                if let previous, Self.restore(service, previous.originals) {
                    driven[id] = nil
                }
                continue
            }

            let entry = previous ?? (originals: Originals(service), mouse: Self.connectedMouse(service))
            switch Self.drive(service, originals: entry.originals, settings: settings.pointer) {
            case .applied:
                driven[id] = entry
            case .unchanged:
                log.error("Could not prepare an acceleration table for \(entry.mouse.name, privacy: .public)")
            case .writeFailed:
                log.error("hidd refused the acceleration table for \(entry.mouse.name, privacy: .public)")
                if Self.restore(service, entry.originals) {
                    driven[id] = nil
                } else {
                    driven[id] = entry
                }
            }
        }
        publishMice()
    }

    private func publishMice() {
        let values = Dictionary(driven.values.map { ($0.mouse.id, $0.mouse) }, uniquingKeysWith: { a, b in
            a.name <= b.name ? a : b
        }).values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        guard values != mice else { return }
        mice = Array(values)
        onMiceChange?(mice)
    }

    // MARK: Drive / restore one HID service

    private enum DriveResult { case applied, unchanged, writeFailed }

    nonisolated private static func drive(_ service: IOHIDServiceClient, originals: Originals, settings: PointerSettings) -> DriveResult {
        let fixed = (property(service, "HIDPointerResolution") as? NSNumber)?.int32Value ?? 0
        let resolution = fixed > 0 ? Double(fixed) / 65536.0 : 400.0
        guard let table = WindowsPointerModel.appleTable(settings: settings, resolution: resolution) else {
            return .unchanged
        }

        let alreadyApplied =
            property(service, typeKey) as? String == indexKey &&
            property(service, tableKey) as? Data == table &&
            (property(service, indexKey) as? NSNumber)?.int32Value == WindowsPointerModel.tableIndex &&
            (property(service, algorithmKey) as? NSNumber)?.int32Value == 0 &&
            ((property(service, rateKey) as? NSNumber)?.int32Value ?? 0) == 0 &&
            ((property(service, multiplierKey) as? NSNumber)?.int32Value ?? unitMultiplier) == unitMultiplier
        if alreadyApplied { return .applied }

        // Backup first, so a failure after any subsequent write can still be undone next launch.
        // The index precedes the type that points at it; the algorithm is written last because that
        // cached key is what makes hidd rebuild the filter's curve from all the other properties.
        guard set(service, backupKey, originals.backup) else { return .unchanged }
        guard set(service, rateKey, NSNumber(value: Int32(0))),
              set(service, multiplierKey, NSNumber(value: unitMultiplier)),
              set(service, indexKey, NSNumber(value: WindowsPointerModel.tableIndex)),
              set(service, tableKey, table as CFData),
              set(service, typeKey, indexKey as CFString),
              set(service, algorithmKey, NSNumber(value: Int32(0)))
        else { return .writeFailed }
        return .applied
    }

    nonisolated private static func restore(_ service: IOHIDServiceClient, _ originals: Originals) -> Bool {
        // HID properties cannot be removed from HIDEventServiceProperties, only overwritten. Missing
        // values are restored to what hidd treats as equivalent: Apple's built-in table, algorithm 2.
        guard set(service, tableKey, (originals.table ?? WindowsPointerModel.appleDefaultTable) as CFData),
              set(service, typeKey, mouseType as CFString),
              set(service, algorithmKey, NSNumber(value: originals.algorithm ?? 2)),
              set(service, rateKey, NSNumber(value: originals.rate ?? 0)),
              set(service, multiplierKey, NSNumber(value: originals.multiplier ?? 0))
        else {
            log.error("Could not restore HID properties; keeping the recovery backup")
            return false
        }
        // Only clear the backup after every restoration write succeeded.
        return set(service, backupKey, NSDictionary())
    }

    // MARK: Diagnostics

    /// `WinFeel --diagnose` prints HID service details and table metadata, without modifying anything.
    nonisolated static func diagnose() -> String {
        var lines: [String] = []
        lines.append("WinFeel HID diagnostics")
        let defaults = PointerSettings()
        guard let lookup = serviceLookup(), let ids = mouseServiceIDs() else {
            return "Private IOHIDEventSystemClient or IORegistry lookup is unavailable on this macOS build."
        }
        let sorted = ids.sorted()
        lines.append("IOHIDEventService mouse candidates: \(sorted.count)")
        for id in sorted {
            guard let service = lookup(id) else { continue }
            let product = property(service, "Product") as? String ?? "?"
            let builtIn = (property(service, "Built-In") as? NSNumber)?.boolValue ?? false
            let vendor = (property(service, "VendorID") as? NSNumber)?.intValue ?? 0
            let pid = (property(service, "ProductID") as? NSNumber)?.intValue ?? 0
            let type = property(service, typeKey) as? String ?? "(absent)"
            let resolution = (property(service, "HIDPointerResolution") as? NSNumber)?.int32Value ?? 0
            let external = isExternalMouse(service)
            lines.append("- \(product) | vendor=0x\(String(vendor, radix: 16)) product=0x\(String(pid, radix: 16)) | builtIn=\(builtIn) | type=\(type) | resolution=\(resolution) | external=\(external)")
            if external {
                let index = (property(service, indexKey) as? NSNumber)?.int32Value
                let algorithm = (property(service, algorithmKey) as? NSNumber)?.int32Value
                let table = property(service, tableKey) as? Data
                let backup = property(service, backupKey) as? [String: Any]
                let debug = property(service, "ServiceFilterDebug")
                var detail = "  index=\(index.map(String.init) ?? "nil") algorithm=\(algorithm.map(String.init) ?? "nil") tableBytes=\(table?.count ?? 0) backup=\(backup?.isEmpty == false)"
                if let debug {
                    let text = String(describing: debug).replacingOccurrences(of: "\n", with: " ")
                    detail += " filter=\(text.prefix(280))"
                }
                lines.append(detail)
            }
        }
        if let table = WindowsPointerModel.appleTable(settings: defaults, resolution: 400) {
            lines.append("Default Windows 11 table @400 dpi: \(table.count) bytes, signature=\(String(data: table[4..<8], encoding: .ascii) ?? "?")")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: Private helpers

    private struct Originals {
        var table: Data?
        var algorithm: Int32?
        var rate: Int32?
        var multiplier: Int32?

        nonisolated init(_ service: IOHIDServiceClient) {
            table = validTable(property(service, tableKey))
            algorithm = validAlgorithm(property(service, algorithmKey))
            rate = validNumber(property(service, rateKey))
            multiplier = validNumber(property(service, multiplierKey))
        }

        /// Values left behind by a previous WinFeel process that did not shut down cleanly.
        nonisolated init?(leftOn service: IOHIDServiceClient) {
            if let backup = property(service, backupKey) as? [String: Any], backup[typeKey] as? String == mouseType {
                table = validTable(backup[tableKey])
                algorithm = validAlgorithm(backup[algorithmKey])
                rate = validNumber(backup[rateKey] ?? property(service, rateKey))
                multiplier = validNumber(backup[multiplierKey] ?? property(service, multiplierKey))
            } else if property(service, typeKey) as? String == indexKey {
                table = nil
                algorithm = nil
                rate = validNumber(property(service, rateKey))
                multiplier = validNumber(property(service, multiplierKey))
            } else {
                return nil
            }
        }

        /// The type entry keeps the dictionary non-empty; an empty dictionary means "not ours".
        nonisolated var backup: CFDictionary {
            var values: [String: Any] = [typeKey: mouseType]
            if let table { values[tableKey] = table }
            if let algorithm { values[algorithmKey] = algorithm }
            if let rate { values[rateKey] = rate }
            if let multiplier { values[multiplierKey] = multiplier }
            return values as CFDictionary
        }
    }

    nonisolated private static func validTable(_ value: Any?) -> Data? {
        guard let data = value as? Data, data.count > 10 else { return nil }
        let signature = [UInt8](data.dropFirst(4).prefix(4))
        guard signature == [0x40, 0x32, 0x30, 0x30] || signature == [0x55, 0x53, 0x42, 0x2A] else { return nil }
        return data
    }

    nonisolated private static func validAlgorithm(_ value: Any?) -> Int32? {
        guard let number = validNumber(value), (0...2).contains(number) else { return nil }
        return number
    }

    nonisolated private static func validNumber(_ value: Any?) -> Int32? {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFNumberGetTypeID() else { return nil }
        return number.int32Value
    }

    nonisolated private static func connectedMouse(_ service: IOHIDServiceClient) -> ConnectedMouse {
        let vendor = (property(service, "VendorID") as? NSNumber)?.intValue ?? 0
        let product = (property(service, "ProductID") as? NSNumber)?.intValue ?? 0
        let fixed = (property(service, "HIDPointerResolution") as? NSNumber)?.int32Value ?? 0
        let resolution = fixed > 0 ? Double(fixed) / 65536.0 : 400.0
        return ConnectedMouse(
            id: "\(vendor)-\(product)",
            name: property(service, "Product") as? String ?? "外接鼠标",
            resolution: resolution,
            vendorID: vendor,
            productID: product)
    }

    /// External Generic Desktop / Mouse services that the filter can drive. Trackpads use another
    /// acceleration type, and Apple's built-in devices carry Built-In = true.
    nonisolated private static func isExternalMouse(_ service: IOHIDServiceClient) -> Bool {
        guard IOHIDServiceClientConformsTo(service, 1, 2) != 0,
              (property(service, "Built-In") as? NSNumber)?.boolValue != true else { return false }
        let type = property(service, typeKey) as? String
        return type == mouseType || type == indexKey
    }

    nonisolated private static func property(_ service: IOHIDServiceClient, _ key: String) -> CFTypeRef? {
        IOHIDServiceClientCopyProperty(service, key as CFString)
    }

    /// Type-check every write. A value of the wrong CF type in these private tables can crash hidd.
    nonisolated private static func set(_ service: IOHIDServiceClient, _ key: String, _ value: CFTypeRef) -> Bool {
        let expected: CFTypeID
        switch key {
        case typeKey: expected = CFStringGetTypeID()
        case tableKey: expected = CFDataGetTypeID()
        case backupKey: expected = CFDictionaryGetTypeID()
        default: expected = CFNumberGetTypeID()
        }
        return CFGetTypeID(value) == expected && IOHIDServiceClientSetProperty(service, key as CFString, value)
    }

    nonisolated private static func mouseMatching() -> CFDictionary {
        ["IOProviderClass": "IOHIDEventService", "DeviceUsagePage": 1, "DeviceUsage": 2] as NSDictionary
    }

    nonisolated private static func mouseServiceIDs() -> Set<UInt64>? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, mouseMatching(), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        var ids = Set<UInt64>()
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            var id: UInt64 = 0
            let result = IORegistryEntryGetRegistryEntryID(entry, &id)
            IOObjectRelease(entry)
            guard result == KERN_SUCCESS else { return nil }
            ids.insert(id)
        }
        return ids
    }

    nonisolated private static func drain(_ iterator: io_iterator_t) {
        while case let entry = IOIteratorNext(iterator), entry != 0 { IOObjectRelease(entry) }
    }

    private typealias CreateClient = @convention(c) (CFAllocator?, Int32, CFDictionary?) -> Unmanaged<IOHIDEventSystemClient>?
    private typealias CopyService = @convention(c) (IOHIDEventSystemClient, UInt64) -> Unmanaged<IOHIDServiceClient>?

    /// A fresh private passive client per pass (hidd may restart between passes). Client type 2 is
    /// what System Settings' Mouse pane uses; the public simple client cannot write acceleration tables.
    nonisolated private static func serviceLookup() -> ((UInt64) -> IOHIDServiceClient?)? {
        let everywhere = UnsafeMutableRawPointer(bitPattern: -2) // RTLD_DEFAULT
        guard let createSym = dlsym(everywhere, "IOHIDEventSystemClientCreateWithType"),
              let copySym = dlsym(everywhere, "IOHIDEventSystemClientCopyServiceForRegistryID") else { return nil }
        let create = unsafeBitCast(createSym, to: CreateClient.self)
        let copy = unsafeBitCast(copySym, to: CopyService.self)
        guard let client = create(kCFAllocatorDefault, 2, nil)?.takeRetainedValue() else { return nil }
        return { copy(client, $0)?.takeRetainedValue() }
    }
}

// MARK: - HID property names

private let typeKey = "HIDPointerAccelerationType"
private let mouseType = "HIDMouseAcceleration"
private let tableKey = "HIDPointerAccelerationTable"
private let algorithmKey = "HIDPointerAccelerationAlgorithm" // 0 table, 1 parametric, 2 automatic
private let rateKey = "HIDPointerReportRate"                  // 0 or absent: no time normalisation
private let multiplierKey = "HIDPointerAccelerationMultiplier"
private let unitMultiplier: Int32 = 0x1_0000
/// Our own acceleration type decouples the mouse from System Settings' tracking-speed slider,
/// which otherwise overwrites the index stored under HIDMouseAcceleration.
private let indexKey = "WinFeelAcceleration"
private let backupKey = "WinFeelOriginalProperties"
private let log = Logger(subsystem: "com.winfeel.app", category: "pointer")
