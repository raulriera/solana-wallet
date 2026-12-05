import CoreFoundation
import Foundation

/// A theme package's manifest.
struct Manifest: Sendable, Equatable {
    let id: UUID
    let name: String
    /// The token values the theme sets, complete or partial.
    let tokens: Tokens.Overrides
    /// The package-relative image paths, by appearance and role.
    let assets: [Appearance: [Palette.Role: String]]

    /// Decodes and validates a manifest.
    ///
    /// - Parameter data: The manifest's UTF-8 JSON bytes.
    /// - Returns: The validated manifest.
    /// - Throws: A validation error for the invalid field.
    static func decode(_ data: Data) throws -> Manifest {
        let json: Any
        do {
            json = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            throw ValidationError(path: "manifest.json", kind: .invalid)
        }
        let root = try object(json, at: "manifest.json")
        let version = try number(root["version"], at: "version")
        guard version.doubleValue.rounded(.towardZero) == version.doubleValue else {
            throw ValidationError(path: "version", kind: .invalid)
        }
        guard version == 1 else {
            throw ValidationError(path: "version", kind: .unsupported)
        }
        let identifier = try string(root["id"], at: "id")
        guard let id = UUID(uuidString: identifier) else {
            throw ValidationError(path: "id", kind: .invalid)
        }
        let name = try string(root["name"], at: "name")
        try validateName(name)
        var overrides = Tokens.Overrides()
        if let suppliedTokens = root["tokens"] {
            let tokens = try object(suppliedTokens, at: "tokens")
            if let suppliedColors = tokens["colors"] {
                overrides.colors = try roles(Palette.Role.allCases, in: suppliedColors, at: "tokens.colors", decode: color)
            }
            if let suppliedDesign = tokens["fontDesign"] {
                overrides.fontDesign = try supported(suppliedDesign, at: "tokens.fontDesign")
            }
        }
        let assets = try root["assets"].map { try roles(Images.roles, in: $0, at: "assets", decode: string) } ?? [:]
        return Manifest(id: id, name: name, tokens: overrides, assets: assets)
    }

    /// Encodes the manifest as JSON.
    ///
    /// - Returns: Readable JSON with sorted keys.
    /// - Throws: A JSON serialization error.
    func encode() throws -> Data {
        let palettes = Self.encoded(tokens.colors) { value in
            switch value {
            case .system(let name): ["system": name.rawValue]
            case .srgb(let red, let green, let blue): ["srgb": String(format: "#%02X%02X%02X", red, green, blue)]
            }
        }
        var encoded: [String: Any] = ["colors": palettes]
        encoded["fontDesign"] = tokens.fontDesign?.rawValue
        let json: [String: Any] = ["version": 1, "id": id.uuidString, "name": name, "tokens": encoded,
                                   "assets": Self.encoded(assets) { $0 }]
        var data = try JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        data.append(0x0A)
        return data
    }

    /// Reads a value for each listed role in each appearance.
    ///
    /// - Parameters:
    ///   - roles: The roles to read; others are ignored.
    ///   - value: A decoded JSON object, keyed by appearance and then by role.
    ///   - path: The object's manifest location.
    ///   - decode: Reads one role's value at its manifest location.
    /// - Returns: The values, by appearance and role.
    /// - Throws: A validation error for an invalid object or value.
    private static func roles<Value>(_ roles: [Palette.Role], in value: Any, at path: String,
                                     decode: (Any, String) throws -> Value) throws -> [Appearance: [Palette.Role: Value]] {
        let appearances = try object(value, at: path)
        var values: [Appearance: [Palette.Role: Value]] = [:]
        for appearance in Appearance.allCases {
            guard let supplied = appearances[appearance.rawValue] else { continue }
            let appearancePath = "\(path).\(appearance.rawValue)"
            let suppliedRoles = try object(supplied, at: appearancePath)
            var decoded: [Palette.Role: Value] = [:]
            for role in roles {
                if let suppliedRole = suppliedRoles[role.rawValue] {
                    decoded[role] = try decode(suppliedRole, "\(appearancePath).\(role.rawValue)")
                }
            }
            values[appearance] = decoded
        }
        return values
    }

    /// Converts values by appearance and role to JSON objects.
    ///
    /// - Parameters:
    ///   - values: The values, by appearance and role.
    ///   - encode: Converts one value to JSON.
    /// - Returns: JSON objects keyed by appearance and then by role.
    private static func encoded<Value>(_ values: [Appearance: [Palette.Role: Value]],
                                       _ encode: (Value) -> Any) -> [String: [String: Any]] {
        Dictionary(uniqueKeysWithValues: values.map { appearance, roles in
            (appearance.rawValue, Dictionary(uniqueKeysWithValues: roles.map { ($0.key.rawValue, encode($0.value)) }))
        })
    }

    /// Throws if a display name is empty or only whitespace.
    ///
    /// - Parameter name: The display name.
    /// - Throws: A validation error if the name is empty or only whitespace.
    static func validateName(_ name: String) throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ValidationError(path: "name", kind: .invalid)
        }
    }

    /// Reads a JSON object.
    ///
    /// - Parameters:
    ///   - value: A decoded JSON value.
    ///   - path: The value's manifest location.
    /// - Returns: The JSON object.
    /// - Throws: A validation error if the value isn't an object.
    private static func object(_ value: Any, at path: String) throws -> [String: Any] {
        guard let object = value as? [String: Any] else {
            throw ValidationError(path: path, kind: .invalid)
        }
        return object
    }

    /// Reads a required JSON string.
    ///
    /// - Parameters:
    ///   - value: The decoded value, or `nil` if the field is missing.
    ///   - path: The value's manifest location.
    /// - Returns: The string.
    /// - Throws: A validation error for a missing or non-string value.
    private static func string(_ value: Any?, at path: String) throws -> String {
        guard let value = value as? String else {
            throw ValidationError(path: path, kind: .invalid)
        }
        return value
    }

    /// Reads a required JSON number.
    ///
    /// - Parameters:
    ///   - value: The decoded value, or `nil` if the field is missing.
    ///   - path: The value's manifest location.
    /// - Returns: The number.
    /// - Throws: A validation error for a missing, Boolean, or non-number value.
    private static func number(_ value: Any?, at path: String) throws -> NSNumber {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
            throw ValidationError(path: path, kind: .invalid)
        }
        return number
    }

    /// Reads a JSON string as one of a type's supported raw values.
    ///
    /// - Parameters:
    ///   - value: The decoded value, or `nil` if the field is missing.
    ///   - path: The value's manifest location.
    /// - Returns: The value for the string.
    /// - Throws: A validation error for a missing, non-string, or unsupported value.
    private static func supported<Value: RawRepresentable<String>>(_ value: Any?, at path: String) throws -> Value {
        let name = try string(value, at: path)
        guard let supported = Value(rawValue: name) else {
            throw ValidationError(path: path, kind: .unsupported)
        }
        return supported
    }

    /// Decodes a color.
    ///
    /// - Parameters:
    ///   - value: The decoded JSON value.
    ///   - path: The color's manifest location.
    /// - Returns: A system or opaque sRGB color.
    /// - Throws: A validation error for an invalid color.
    private static func color(_ value: Any, at path: String) throws -> Color {
        let object = try object(value, at: path)
        guard ["system", "srgb"].count(where: { object[$0] != nil }) == 1 else {
            throw ValidationError(path: path, kind: .invalid)
        }
        if let system = object["system"] {
            return .system(try supported(system, at: "\(path).system"))
        }
        let hex = try string(object["srgb"], at: "\(path).srgb")
        let digits = hex.dropFirst()
        guard hex.first == "#", hex.utf8.count == 7,
              digits.utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }),
              let number = UInt32(digits, radix: 16) else {
            throw ValidationError(path: "\(path).srgb", kind: .invalid)
        }
        return .srgb(red: UInt8((number >> 16) & 255), green: UInt8((number >> 8) & 255), blue: UInt8(number & 255))
    }
}
