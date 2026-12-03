// Puts text from standard input on the Mac clipboard for pasteboard.sh, marked concealed so clipboard history
// skips it and kept to this Mac so Universal Clipboard doesn't share it, and puts back what it held before.
// The Simulator still syncs concealed text, but not transient text.
// Usage: swift clipboard.swift put | restore

import AppKit

let pasteboard = NSPasteboard.general
let owner = NSPasteboard.PasteboardType("com.raulriera.pubkey.app-store-screenshots")
let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
let saved = FileManager.default.temporaryDirectory.appending(path: "app-store-screenshots-clipboard.plist")

/// Saves every item on the clipboard, unless it holds a concealed value, such as a password.
func save() throws {
    if FileManager.default.fileExists(atPath: saved.path) {
        try FileManager.default.removeItem(at: saved)
    }
    guard pasteboard.types?.contains(concealed) != true else { return }
    let items = (pasteboard.pasteboardItems ?? []).map { item in
        Dictionary(
            uniqueKeysWithValues: item.types.compactMap { type in item.data(forType: type).map { (type.rawValue, $0) } }
        )
    }
    try PropertyListSerialization.data(fromPropertyList: items, format: .binary, options: 0).write(to: saved)
}

/// Replaces the clipboard with the saved items, or with empty text when nothing was saved, so the simulator's
/// mirror drops the text too.
func restore() throws {
    pasteboard.clearContents()
    guard FileManager.default.fileExists(atPath: saved.path) else {
        pasteboard.setString("", forType: .string)
        return
    }
    let data = try Data(contentsOf: saved)
    guard let items = try PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Data]] else {
        throw CocoaError(.fileReadCorruptFile, userInfo: [NSFilePathErrorKey: saved.path])
    }
    if items.isEmpty { pasteboard.setString("", forType: .string) }
    pasteboard.writeObjects(
        items.map { values in
            let item = NSPasteboardItem()
            for (type, value) in values { item.setData(value, forType: NSPasteboard.PasteboardType(type)) }
            return item
        }
    )
    try FileManager.default.removeItem(at: saved)
}

let holdsOwnText = pasteboard.types?.contains(owner) == true
switch CommandLine.arguments.dropFirst().first {
case "put":
    let text = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
    if !holdsOwnText { try save() }
    pasteboard.prepareForNewContents(with: .currentHostOnly)
    pasteboard.setString(text, forType: .string)
    for type in [concealed, owner] { pasteboard.setData(Data(), forType: type) }
case "restore":
    if holdsOwnText {
        try restore()
    } else if FileManager.default.fileExists(atPath: saved.path) {
        try FileManager.default.removeItem(at: saved)
    }
default:
    FileHandle.standardError.write(Data("Usage: swift clipboard.swift put | restore\n".utf8))
    exit(2)
}
