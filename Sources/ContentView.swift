import SwiftUI

enum AppLanguage: String {
    case vi
    case en
}

struct ContentView: View {
    @State private var result: UDIDExtractionResult = UDIDExtractor.readFromMainBundle()
    @State private var selectedIndex: Int = 0
    @State private var qrMode: QRPayloadMode = .udidOnly
    @State private var language: AppLanguage = .vi

    private var selectedUDID: String? {
        guard !result.udids.isEmpty else { return nil }
        let safeIndex = min(max(0, selectedIndex), result.udids.count - 1)
        return result.udids[safeIndex]
    }

    private func t(_ vi: String, _ en: String) -> String {
        language == .vi ? vi : en
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.08, blue: 0.15),
                    Color(red: 0.07, green: 0.12, blue: 0.22),
                    Color(red: 0.04, green: 0.06, blue: 0.11)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 36) {
                headerBar

                if let udid = selectedUDID {
                    HStack(alignment: .top, spacing: 56) {
                        leftInfoColumn(udid: udid)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        rightQRColumn(udid: udid)
                            .frame(width: 600)
                    }
                } else {
                    unavailableView
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 84)
            .padding(.vertical, 54)
        }
        .onAppear {
            reload()
        }
    }

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 24) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 14) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(Color(red: 0.22, green: 0.84, blue: 0.78))
                    Text("UDID QR · Apple TV")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                Text(t(
                    "Đọc UDID trực tiếp từ chứng chỉ sideload trên Apple TV & quét QR ngay trên điện thoại",
                    "Read hardware UDID from the sideloaded Apple TV provisioning profile and scan via QR"
                ))
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(Color.white.opacity(0.72))
            }

            Spacer()

            HStack(spacing: 16) {
                Button {
                    qrMode = (qrMode == .udidOnly) ? .fullSummary : .udidOnly
                } label: {
                    Label(
                        qrMode == .udidOnly
                            ? t("QR: Chỉ UDID", "QR: UDID Only")
                            : t("QR: Kèm máy", "QR: Full Info"),
                        systemImage: qrMode == .udidOnly ? "barcode" : "doc.text"
                    )
                    .font(.system(size: 22, weight: .semibold))
                }

                Button {
                    reload()
                } label: {
                    Label(t("Đọc lại", "Refresh"), systemImage: "arrow.clockwise")
                        .font(.system(size: 22, weight: .semibold))
                }

                Button {
                    language = (language == .vi) ? .en : .vi
                } label: {
                    Text(language == .vi ? "VN" : "EN")
                        .font(.system(size: 22, weight: .bold))
                }
            }
        }
    }

    private func leftInfoColumn(udid: String) -> some View {
        VStack(alignment: .leading, spacing: 26) {
            // Primary UDID Card
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    Text(t("MÃ UDID CỦA APPLE TV", "APPLE TV UDID"))
                        .font(.system(size: 20, weight: .bold))
                        .tracking(1.6)
                        .foregroundStyle(Color(red: 0.22, green: 0.84, blue: 0.78))
                    Spacer()
                    sourceBadge
                }

                Text(udid)
                    .font(.system(size: udid.count > 28 ? 30 : 40, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)

                Text(t(
                    "Độ dài: \(udid.count) ký tự · Quét mã QR bên phải bằng camera iPhone hoặc Android để sao chép chính xác không sai ký tự.",
                    "Length: \(udid.count) chars · Scan the QR code on the right with iPhone or Android camera to copy accurately."
                ))
                .font(.system(size: 21))
                .foregroundStyle(Color.white.opacity(0.72))
            }
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(Color(red: 0.22, green: 0.84, blue: 0.78).opacity(0.45), lineWidth: 2)
                    )
            )

            // Multi-device warning & switcher when ProvisionedDevices > 1
            if result.udids.count > 1 {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.orange)
                        Text(t(
                            "Tài khoản Apple ID này đang gắn \(result.udids.count) thiết bị trong profile",
                            "This provisioning profile contains \(result.udids.count) registered devices"
                        ))
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Color.orange)
                    }

                    Text(t(
                        "Chọn từng UDID bên dưới để đổi mã QR. Để chắc chắn chỉ có đúng 1 UDID của Apple TV, hãy ký bằng Apple ID miễn phí chỉ gắn duy nhất chiếc Apple TV này.",
                        "Select a UDID below to switch the QR code. To guarantee a single Apple TV UDID, sign with a Free Apple ID paired only to this Apple TV."
                    ))
                    .font(.system(size: 20))
                    .foregroundStyle(Color.white.opacity(0.78))

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(Array(result.udids.enumerated()), id: \.offset) { idx, item in
                                Button {
                                    selectedIndex = idx
                                } label: {
                                    HStack(spacing: 10) {
                                        if idx == selectedIndex {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(Color(red: 0.22, green: 0.84, blue: 0.78))
                                        }
                                        Text("#\(idx + 1) · \(item.prefix(10))…\(item.suffix(4))")
                                            .font(.system(size: 20, weight: .semibold, design: .monospaced))
                                    }
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 10)
                                }
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.orange.opacity(0.12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(Color.orange.opacity(0.45), lineWidth: 1.5)
                        )
                )
            }

            // Hardware & Profile Metadata
            VStack(alignment: .leading, spacing: 14) {
                Text(t("THÔNG TIN THIẾT BỊ & CHỨNG CHỈ", "DEVICE & PROFILE DETAILS"))
                    .font(.system(size: 19, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(Color.white.opacity(0.6))

                infoRow(
                    label: t("Thiết bị", "Device"),
                    value: result.deviceModelName == result.deviceModelID
                        ? result.deviceModelID
                        : "\(result.deviceModelName) (\(result.deviceModelID))"
                )
                infoRow(label: "tvOS", value: result.osVersion)
                if let team = result.profile?.teamName {
                    let teamSuffix = result.profile?.teamID.map { " (\($0))" } ?? ""
                    infoRow(label: t("Nhóm ký", "Signing Team"), value: "\(team)\(teamSuffix)")
                }
                if let profileName = result.profile?.profileName {
                    infoRow(label: "Profile", value: profileName)
                }
                if let exp = result.profile?.expirationDate {
                    let formatted = exp.formatted(date: .abbreviated, time: .shortened)
                    let days = result.profile?.daysRemaining()
                    let suffix = days.map { d in
                        t(" (còn \(max(0, d)) ngày)", " (\(max(0, d))d left)")
                    } ?? ""
                    infoRow(label: t("Hết hạn chứng chỉ", "Profile Expires"), value: "\(formatted)\(suffix)")
                }
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color.white.opacity(0.06))
            )
        }
    }

    private func rightQRColumn(udid: String) -> some View {
        let payload = QRGenerator.payload(udid: udid, result: result, mode: qrMode)
        let qrImage = QRGenerator.makeImage(for: payload, targetPixelSize: 960)

        return VStack(spacing: 24) {
            ZStack {
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.45), radius: 28, x: 0, y: 14)

                if let qrImage {
                    Image(uiImage: qrImage)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .padding(24)
                } else {
                    Text(t("Không tạo được mã QR", "Failed to generate QR"))
                        .foregroundStyle(.black)
                        .font(.system(size: 24, weight: .semibold))
                }
            }
            .frame(width: 560, height: 560)

            VStack(spacing: 8) {
                Text(t("QUÉT QR ĐỂ NHẬN UDID", "SCAN QR TO COPY UDID"))
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)

                Text(
                    qrMode == .udidOnly
                        ? t("Nội dung QR: Chỉ chuỗi UDID thuần", "QR Content: Raw UDID string only")
                        : t("Nội dung QR: UDID + Model + tvOS", "QR Content: UDID + Model + tvOS")
                )
                .font(.system(size: 21))
                .foregroundStyle(Color(red: 0.22, green: 0.84, blue: 0.78))
            }
        }
    }

    private var unavailableView: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 16) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 46))
                    .foregroundStyle(Color.orange)
                Text(t("Không tìm thấy UDID trong bản cài đặt này", "No UDID Found in This App Bundle"))
                    .font(.system(size: 38, weight: .bold))
                    .foregroundStyle(.white)
            }

            Text(unavailableDescription)
                .font(.system(size: 26))
                .foregroundStyle(Color.white.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 12) {
                Text(t("Cách khắc phục:", "How to fix:"))
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(Color(red: 0.22, green: 0.84, blue: 0.78))
                Text(t(
                    "1. Cài file TVUDID-QR.ipa bằng chứng chỉ Apple ID miễn phí (hoặc chứng chỉ Development / Ad Hoc) qua 4AppleTV, Sideloadly hoặc Xcode.",
                    "1. Sideload TVUDID-QR.ipa using a Free Apple ID (or Development / Ad Hoc profile) via 4AppleTV, Sideloadly, or Xcode."
                ))
                .font(.system(size: 23))
                .foregroundStyle(Color.white.opacity(0.82))
                Text(t(
                    "2. Không dùng chứng chỉ Enterprise (ProvisionsAllDevices = true) vì Apple không ghi danh sách UDID vào loại profile đó.",
                    "2. Do not sign with an Enterprise certificate (ProvisionsAllDevices = true), because Enterprise profiles omit ProvisionedDevices."
                ))
                .font(.system(size: 23))
                .foregroundStyle(Color.white.opacity(0.82))
            }
            .padding(28)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.white.opacity(0.06))
            )

            infoRow(
                label: t("Thiết bị hiện tại", "Current Device"),
                value: "\(result.deviceModelName) (\(result.deviceModelID)) · \(result.osVersion)"
            )
        }
        .padding(40)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.white.opacity(0.07))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.orange.opacity(0.45), lineWidth: 2)
                )
        )
    }

    private var unavailableDescription: String {
        guard case .unavailable(let reason) = result.source else {
            return ""
        }
        switch reason {
        case .missingEmbeddedProfile:
            return t(
                "Không tìm thấy tệp embedded.mobileprovision trong gói ứng dụng (bình thường nếu chạy trên tvOS Simulator hoặc cài từ App Store).",
                "embedded.mobileprovision was not found in the app bundle (expected on tvOS Simulator or App Store builds)."
            )
        case .enterpriseProfileNoDeviceList:
            return t(
                "Ứng dụng đang được ký bằng chứng chỉ Enterprise (ProvisionsAllDevices = true) nên không có mảng ProvisionedDevices chứa UDID máy.",
                "This app is signed with an Enterprise certificate (ProvisionsAllDevices = true), which does not list device UDIDs."
            )
        case .profileMissingProvisionedDevices:
            return t(
                "Đã đọc được embedded.mobileprovision nhưng không có mục ProvisionedDevices.",
                "embedded.mobileprovision was parsed, but it contains no ProvisionedDevices entries."
            )
        case .unreadableProfile:
            return t(
                "Tệp embedded.mobileprovision tồn tại nhưng không thể phân tích XML plist bên trong.",
                "embedded.mobileprovision exists, but its embedded XML plist could not be decoded."
            )
        }
    }

    @ViewBuilder
    private var sourceBadge: some View {
        let (label, color): (String, Color) = {
            switch result.source {
            case .injectedInfoPlist:
                return (t("Nguồn: 4AppleTV Direct", "Source: 4AppleTV Direct"), Color.green)
            case .embeddedProvisioningProfile:
                return ("embedded.mobileprovision", Color(red: 0.22, green: 0.84, blue: 0.78))
            case .demo:
                return ("DEMO MODE", Color.purple)
            case .unavailable:
                return (t("Chưa có UDID", "Unavailable"), Color.orange)
            }
        }()

        Text(label)
            .font(.system(size: 18, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(color.opacity(0.18))
            )
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 18) {
            Text(label)
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.6))
                .frame(width: 210, alignment: .leading)
            Text(value)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
    }

    private func reload() {
        result = UDIDExtractor.readFromMainBundle()
        if selectedIndex >= result.udids.count {
            selectedIndex = 0
        }
    }
}
