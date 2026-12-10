import Foundation

@main
enum UDIDExtractorTestRunner {
    static var passed = 0
    static var failed = 0

    static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        if condition() {
            passed += 1
            print("PASS: \(message)")
        } else {
            failed += 1
            fputs("FAIL: \(message)\n", stderr)
        }
    }

    static func makeCMSWrappedProfile(xml: String) -> Data {
        var blob = Data([0x30, 0x82, 0x10, 0x20, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x07, 0x02])
        blob.append(Data(xml.utf8))
        blob.append(Data([0x31, 0x82, 0x04, 0x00, 0xDE, 0xAD, 0xBE, 0xEF]))
        return blob
    }

    static func main() {
        let singleDeviceXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>AppIDName</key>
            <string>UDID QR</string>
            <key>CreationDate</key>
            <date>2026-12-10T00:00:00Z</date>
            <key>ExpirationDate</key>
            <date>2026-12-17T00:00:00Z</date>
            <key>Name</key>
            <string>tvOS Team Provisioning Profile: com.hongson117.tvudidqr</string>
            <key>ProvisionedDevices</key>
            <array>
                <string>00008110-001234567890001E</string>
            </array>
            <key>TeamIdentifier</key>
            <array>
                <string>ABCD123456</string>
            </array>
            <key>TeamName</key>
            <string>Sơn Hồng Personal Team</string>
            <key>Entitlements</key>
            <dict>
                <key>application-identifier</key>
                <string>ABCD123456.com.hongson117.tvudidqr</string>
                <key>com.apple.developer.team-identifier</key>
                <string>ABCD123456</string>
            </dict>
        </dict>
        </plist>
        """

        // 1. CMS-wrapped single device profile with UTF-8 Vietnamese team name
        let cmsData = makeCMSWrappedProfile(xml: singleDeviceXML)
        let parsedSingle = UDIDExtractor.parseMobileProvision(cmsData)
        expect(parsedSingle != nil, "CMS-wrapped profile parses cleanly")
        expect(parsedSingle?.udids == ["00008110-001234567890001E"], "Single UDID extracted accurately")
        expect(parsedSingle?.teamName == "Sơn Hồng Personal Team", "UTF-8 Vietnamese TeamName preserved")
        expect(parsedSingle?.teamID == "ABCD123456", "TeamID extracted")
        expect(parsedSingle?.provisionsAllDevices == false, "ProvisionsAllDevices is false")

        // 2. Multi-device profile with duplicate & whitespace trimming
        let multiDeviceXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0">
        <dict>
            <key>Name</key>
            <string>Multi Device Profile</string>
            <key>ProvisionedDevices</key>
            <array>
                <string> 00008110-001234567890001E </string>
                <string>00008110-001234567890001e</string>
                <string>0123456789abcdef0123456789abcdef01234567</string>
            </array>
        </dict>
        </plist>
        """
        let parsedMulti = UDIDExtractor.parseMobileProvision(makeCMSWrappedProfile(xml: multiDeviceXML))
        expect(parsedMulti?.udids.count == 2, "Duplicate UDID deduplicated case-insensitively")
        expect(parsedMulti?.udids.first == "00008110-001234567890001E", "Whitespace trimmed on first UDID")

        // 3. Enterprise profile (ProvisionsAllDevices = true)
        let enterpriseXML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0">
        <dict>
            <key>Name</key>
            <string>Enterprise Profile</string>
            <key>ProvisionsAllDevices</key>
            <true/>
        </dict>
        </plist>
        """
        let enterpriseRes = UDIDExtractor.resolve(
            infoDictionary: ["CFBundleIdentifier": "com.hongson117.tvudidqr"],
            embeddedProvisionData: makeCMSWrappedProfile(xml: enterpriseXML),
            deviceModelID: "AppleTV14,1",
            osVersion: "Version 18.0"
        )
        expect(enterpriseRes.source == .unavailable(.enterpriseProfileNoDeviceList), "Enterprise profile reports unavailable enterprise reason")
        expect(enterpriseRes.udids.isEmpty, "Enterprise profile yields empty UDID list")
        expect(enterpriseRes.deviceModelName == "Apple TV 4K (3rd gen)", "AppleTV14,1 maps to 3rd gen 4K")

        // 4. Hardware UDID validator rejects RemotePairing 36-char UUIDs
        expect(UDIDExtractor.isPlausibleHardwareUDID("00008110-001234567890001E"), "Accepts 25-char modern Apple Silicon UDID")
        expect(UDIDExtractor.isPlausibleHardwareUDID("0123456789ABCDEF0123456789ABCDEF01234567"), "Accepts 40-char legacy Apple TV HD UDID")
        expect(!UDIDExtractor.isPlausibleHardwareUDID("12345678-1234-1234-1234-1234567890AB"), "Rejects 36-char RemotePairing UUID")
        expect(!UDIDExtractor.isPlausibleHardwareUDID("not-a-udid"), "Rejects arbitrary strings")

        // 5. Injected Info.plist priority & invalid-injected fallback
        let injectedRes = UDIDExtractor.resolve(
            infoDictionary: [
                "CFBundleIdentifier": "com.hongson117.tvudidqr",
                UDIDExtractor.injectedInfoPlistKey: "00008020-000111222333444E"
            ],
            embeddedProvisionData: cmsData,
            deviceModelID: "AppleTV11,1",
            osVersion: "Version 18.0"
        )
        expect(injectedRes.source == .injectedInfoPlist, "Valid injected UDID takes priority")
        expect(injectedRes.udids == ["00008020-000111222333444E"], "Injected UDID returned verbatim")

        let badInjectedRes = UDIDExtractor.resolve(
            infoDictionary: [
                "CFBundleIdentifier": "com.hongson117.tvudidqr",
                UDIDExtractor.injectedInfoPlistKey: "12345678-1234-1234-1234-1234567890AB"
            ],
            embeddedProvisionData: cmsData,
            deviceModelID: "AppleTV14,1",
            osVersion: "Version 18.0"
        )
        expect(badInjectedRes.source == .embeddedProvisioningProfile, "Invalid RemotePairing UUID injection falls back to embedded.mobileprovision")
        expect(badInjectedRes.udids == ["00008110-001234567890001E"], "Fallback extracts real UDID")

        // 6. Corrupted / missing profile handling
        expect(UDIDExtractor.parseMobileProvision(Data([0x00, 0x01, 0x02])) == nil, "Corrupted bytes safely return nil")
        let missingRes = UDIDExtractor.resolve(
            infoDictionary: [:],
            embeddedProvisionData: nil,
            deviceModelID: "AppleTV14,1",
            osVersion: "Version 18.0"
        )
        expect(missingRes.source == .unavailable(.missingEmbeddedProfile), "Missing profile reports missingEmbeddedProfile")

        print("Summary: \(passed) passed, \(failed) failed")
        exit(failed == 0 ? 0 : 1)
    }
}
