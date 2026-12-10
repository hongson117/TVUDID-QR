import Darwin
import Foundation

public struct ProvisioningProfileData: Equatable {
    public let udids: [String]
    public let profileName: String?
    public let teamName: String?
    public let teamID: String?
    public let appIDName: String?
    public let applicationIdentifier: String?
    public let creationDate: Date?
    public let expirationDate: Date?
    public let provisionsAllDevices: Bool

    public init(
        udids: [String],
        profileName: String?,
        teamName: String?,
        teamID: String?,
        appIDName: String?,
        applicationIdentifier: String?,
        creationDate: Date?,
        expirationDate: Date?,
        provisionsAllDevices: Bool
    ) {
        self.udids = udids
        self.profileName = profileName
        self.teamName = teamName
        self.teamID = teamID
        self.appIDName = appIDName
        self.applicationIdentifier = applicationIdentifier
        self.creationDate = creationDate
        self.expirationDate = expirationDate
        self.provisionsAllDevices = provisionsAllDevices
    }

    public func daysRemaining(from now: Date = Date()) -> Int? {
        guard let expirationDate else { return nil }
        return Int(ceil(expirationDate.timeIntervalSince(now) / 86400.0))
    }
}

public enum UDIDSource: Equatable {
    case injectedInfoPlist
    case embeddedProvisioningProfile
    case demo
    case unavailable(UnavailableReason)
}

public enum UnavailableReason: Equatable {
    case missingEmbeddedProfile
    case enterpriseProfileNoDeviceList
    case profileMissingProvisionedDevices
    case unreadableProfile
}

public struct UDIDExtractionResult: Equatable {
    public let source: UDIDSource
    public let udids: [String]
    public let profile: ProvisioningProfileData?
    public let deviceModelID: String
    public let deviceModelName: String
    public let osVersion: String
    public let bundleIdentifier: String

    public init(
        source: UDIDSource,
        udids: [String],
        profile: ProvisioningProfileData?,
        deviceModelID: String,
        deviceModelName: String,
        osVersion: String,
        bundleIdentifier: String
    ) {
        self.source = source
        self.udids = udids
        self.profile = profile
        self.deviceModelID = deviceModelID
        self.deviceModelName = deviceModelName
        self.osVersion = osVersion
        self.bundleIdentifier = bundleIdentifier
    }
}

public enum UDIDExtractor {
    public static let injectedInfoPlistKey = "TVS_TARGET_UDID"

    /// Validates canonical Apple hardware UDID formats:
    /// - Modern Apple Silicon / A12+ format: `XXXXXXXX-XXXXXXXXXXXXXXXX` (8 hex, hyphen, 16 hex)
    /// - Legacy 40-char SHA1-style format: 40 hex characters (e.g. Apple TV HD)
    /// Explicitly rejects 36-char RFC-4122 RemotePairing UUIDs (`8-4-4-4-12`).
    public static func isPlausibleHardwareUDID(_ raw: String) -> Bool {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.count == 40 {
            return s.unicodeScalars.allSatisfy(isHexScalar)
        }
        if s.count == 25 {
            let parts = s.split(separator: "-", omittingEmptySubsequences: false)
            guard parts.count == 2, parts[0].count == 8, parts[1].count == 16 else {
                return false
            }
            return parts[0].unicodeScalars.allSatisfy(isHexScalar)
                && parts[1].unicodeScalars.allSatisfy(isHexScalar)
        }
        return false
    }

    private static func isHexScalar(_ scalar: UnicodeScalar) -> Bool {
        switch scalar.value {
        case 0x30...0x39, 0x41...0x46, 0x61...0x66:
            return true
        default:
            return false
        }
    }

    /// Extracts and parses the XML plist embedded inside a CMS/PKCS#7 `.mobileprovision` blob.
    /// Searches directly on raw `Data` bytes so UTF-8 strings (e.g. accented team names) are preserved intact.
    public static func parseMobileProvision(_ data: Data) -> ProvisioningProfileData? {
        let plistDict: [String: Any]?
        if let direct = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any] {
            plistDict = direct
        } else {
            let xmlMarker = Data("<?xml".utf8)
            let plistOpenMarker = Data("<plist".utf8)
            let plistCloseMarker = Data("</plist>".utf8)
            guard let startRange = data.range(of: xmlMarker) ?? data.range(of: plistOpenMarker),
                  let endRange = data.range(of: plistCloseMarker, options: [], in: startRange.lowerBound..<data.endIndex) else {
                return nil
            }
            let slice = data.subdata(in: startRange.lowerBound..<endRange.upperBound)
            plistDict = (try? PropertyListSerialization.propertyList(from: slice, options: [], format: nil)) as? [String: Any]
        }

        guard let dict = plistDict else { return nil }

        let rawDevices = dict["ProvisionedDevices"] as? [String] ?? []
        var seen = Set<String>()
        var cleanUDIDs: [String] = []
        for entry in rawDevices {
            let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.uppercased()
            if seen.insert(key).inserted {
                cleanUDIDs.append(trimmed)
            }
        }

        let entitlements = dict["Entitlements"] as? [String: Any]
        let teams = dict["TeamIdentifier"] as? [String] ?? []
        let teamID = teams.first.flatMap(nonEmpty)
            ?? nonEmpty(entitlements?["com.apple.developer.team-identifier"] as? String)
        let appID = nonEmpty(entitlements?["application-identifier"] as? String)
        let provisionsAll = (dict["ProvisionsAllDevices"] as? Bool) ?? false

        return ProvisioningProfileData(
            udids: cleanUDIDs,
            profileName: nonEmpty(dict["Name"] as? String),
            teamName: nonEmpty(dict["TeamName"] as? String),
            teamID: teamID,
            appIDName: nonEmpty(dict["AppIDName"] as? String),
            applicationIdentifier: appID,
            creationDate: dict["CreationDate"] as? Date,
            expirationDate: dict["ExpirationDate"] as? Date,
            provisionsAllDevices: provisionsAll
        )
    }

    /// Resolves UDIDs using injected `Info.plist` key first (if valid hardware UDID), then `embedded.mobileprovision`.
    public static func resolve(
        infoDictionary: [String: Any],
        embeddedProvisionData: Data?,
        deviceModelID: String,
        osVersion: String,
        demoMode: Bool = false
    ) -> UDIDExtractionResult {
        let bundleID = nonEmpty(infoDictionary["CFBundleIdentifier"] as? String) ?? "com.hongson117.tvudidqr"
        let modelName = friendlyAppleTVModelName(for: deviceModelID)

        if demoMode {
            let demoProfile = ProvisioningProfileData(
                udids: ["00008110-001234567890001E"],
                profileName: "tvOS Team Provisioning Profile (Demo)",
                teamName: "Personal Team (Demo)",
                teamID: "DEMO123456",
                appIDName: "UDID QR",
                applicationIdentifier: "DEMO123456.com.hongson117.tvudidqr",
                creationDate: Date(),
                expirationDate: Date().addingTimeInterval(7 * 86400),
                provisionsAllDevices: false
            )
            return UDIDExtractionResult(
                source: .demo,
                udids: demoProfile.udids,
                profile: demoProfile,
                deviceModelID: deviceModelID,
                deviceModelName: modelName,
                osVersion: osVersion,
                bundleIdentifier: bundleID
            )
        }

        let parsedProfile: ProvisioningProfileData? = embeddedProvisionData.flatMap(parseMobileProvision)

        if let injectedRaw = infoDictionary[injectedInfoPlistKey] as? String {
            let injected = injectedRaw.trimmingCharacters(in: .whitespacesAndNewlines)
            if isPlausibleHardwareUDID(injected) {
                return UDIDExtractionResult(
                    source: .injectedInfoPlist,
                    udids: [injected],
                    profile: parsedProfile,
                    deviceModelID: deviceModelID,
                    deviceModelName: modelName,
                    osVersion: osVersion,
                    bundleIdentifier: bundleID
                )
            }
        }

        guard let rawData = embeddedProvisionData else {
            return UDIDExtractionResult(
                source: .unavailable(.missingEmbeddedProfile),
                udids: [],
                profile: nil,
                deviceModelID: deviceModelID,
                deviceModelName: modelName,
                osVersion: osVersion,
                bundleIdentifier: bundleID
            )
        }

        guard let profile = parsedProfile else {
            return UDIDExtractionResult(
                source: .unavailable(.unreadableProfile),
                udids: [],
                profile: nil,
                deviceModelID: deviceModelID,
                deviceModelName: modelName,
                osVersion: osVersion,
                bundleIdentifier: bundleID
            )
        }

        if !profile.udids.isEmpty {
            return UDIDExtractionResult(
                source: .embeddedProvisioningProfile,
                udids: profile.udids,
                profile: profile,
                deviceModelID: deviceModelID,
                deviceModelName: modelName,
                osVersion: osVersion,
                bundleIdentifier: bundleID
            )
        }

        let reason: UnavailableReason = profile.provisionsAllDevices
            ? .enterpriseProfileNoDeviceList
            : .profileMissingProvisionedDevices
        return UDIDExtractionResult(
            source: .unavailable(reason),
            udids: [],
            profile: profile,
            deviceModelID: deviceModelID,
            deviceModelName: modelName,
            osVersion: osVersion,
            bundleIdentifier: bundleID
        )
    }

    public static func readFromMainBundle() -> UDIDExtractionResult {
        let args = ProcessInfo.processInfo.arguments
        let demoMode = args.contains("-UDIDQRDemo")
            || UserDefaults.standard.bool(forKey: "UDIDQRDemo")
        let info = Bundle.main.infoDictionary ?? [:]
        let provisionData: Data? = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
            .flatMap { try? Data(contentsOf: $0) }
        return resolve(
            infoDictionary: info,
            embeddedProvisionData: provisionData,
            deviceModelID: currentHardwareMachine(),
            osVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            demoMode: demoMode
        )
    }

    public static func currentHardwareMachine() -> String {
        var size: Int = 0
        sysctlbyname("hw.machine", nil, &size, nil, 0)
        guard size > 1 else { return "AppleTV" }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.machine", &buf, &size, nil, 0) == 0 else {
            return "AppleTV"
        }
        return String(cString: buf)
    }

    public static func friendlyAppleTVModelName(for machine: String) -> String {
        switch machine {
        case "AppleTV5,3":
            return "Apple TV HD (4th gen)"
        case "AppleTV6,2":
            return "Apple TV 4K (1st gen)"
        case "AppleTV11,1":
            return "Apple TV 4K (2nd gen)"
        case "AppleTV14,1":
            return "Apple TV 4K (3rd gen)"
        default:
            return machine
        }
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
