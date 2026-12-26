import CoreGraphics
import CoreText
import Foundation
import UIKit

public enum PDFExportError: Error, Equatable {
    case bundledFontNotFound
    case bundledFontLoadFailed
}

public struct ShiftPDFExportOptions: Equatable, Sendable {
    public var salonName: String
    public var salonAddress: String?
    public var language: AppLanguage
    public var omitDollarValues: Bool

    public init(
        salonName: String,
        salonAddress: String? = nil,
        language: AppLanguage,
        omitDollarValues: Bool = false
    ) {
        self.salonName = salonName
        self.salonAddress = salonAddress
        self.language = language
        self.omitDollarValues = omitDollarValues
    }
}

/// Offline UTF-8 PDF exporter rendering EXCLUSIVELY with the bundled TrueType font
/// (`shared/Fonts/NotoSans-Regular.ttf`) — NEVER iOS `SF Pro` / `UIFont.systemFont` —
/// so Vietnamese diacritics, glyph metrics, and pagination match Phase 2 Android `PdfDocument`.
public enum BundledFontPDFExporter {
    public static let bundledFontFilename = "NotoSans-Regular"
    public static let bundledFontExtension = "ttf"

    private static let fontCacheLock = NSLock()
    private static var cachedCGFontByURL: [URL: CGFont] = [:]

    private static func loadBundledCGFont(bundle: Bundle = .main) throws -> CGFont {
        let url = bundle.url(forResource: bundledFontFilename, withExtension: bundledFontExtension, subdirectory: "Fonts")
            ?? bundle.url(forResource: bundledFontFilename, withExtension: bundledFontExtension)
        guard let fontURL = url else {
            throw PDFExportError.bundledFontNotFound
        }
        fontCacheLock.lock()
        if let cached = cachedCGFontByURL[fontURL] {
            fontCacheLock.unlock()
            return cached
        }
        fontCacheLock.unlock()

        guard let dataProvider = CGDataProvider(url: fontURL as CFURL),
              let cgFont = CGFont(dataProvider) else {
            throw PDFExportError.bundledFontLoadFailed
        }
        fontCacheLock.lock()
        cachedCGFontByURL[fontURL] = cgFont
        fontCacheLock.unlock()
        return cgFont
    }

    public static func loadBundledFont(size: CGFloat, bundle: Bundle = .main) throws -> UIFont {
        let cgFont = try loadBundledCGFont(bundle: bundle)
        let ctFont = CTFontCreateWithGraphicsFont(cgFont, size, nil, nil)
        return ctFont as UIFont
    }

    public static func renderShiftReportPDF(
        summary: ShiftMetricsSummary,
        renderedEvents: [String],
        options: ShiftPDFExportOptions,
        bundle: Bundle = .main
    ) throws -> Data {
        let cgFont = try loadBundledCGFont(bundle: bundle)
        let titleFont = CTFontCreateWithGraphicsFont(cgFont, 18, nil, nil) as UIFont
        let headingFont = CTFontCreateWithGraphicsFont(cgFont, 13, nil, nil) as UIFont
        let bodyFont = CTFontCreateWithGraphicsFont(cgFont, 10.5, nil, nil) as UIFont

        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792) // US Letter
        let margin: CGFloat = 44
        let contentWidth = pageRect.width - margin * 2
        let espresso = UIColor(red: 74 / 255, green: 53 / 255, blue: 40 / 255, alpha: 1)
        let muted = UIColor(red: 122 / 255, green: 99 / 255, blue: 85 / 255, alpha: 1)

        let isVi = (options.language == .vi)
        let statusLabel = summary.isInProgress
            ? (isVi ? "Đang diễn ra (In-Progress)" : "In-Progress")
            : (isVi ? "Đã đóng ca" : "Closed")

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        return renderer.pdfData { ctx in
            var cursorY: CGFloat = margin

            func beginNewPage() {
                ctx.beginPage()
                cursorY = margin
            }

            func drawLine(_ text: String, font: UIFont, color: UIColor, spacingAfter: CGFloat = 6) {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color
                ]
                let bounding = (text as NSString).boundingRect(
                    with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attrs,
                    context: nil
                )
                if cursorY + bounding.height > pageRect.height - margin {
                    beginNewPage()
                }
                (text as NSString).draw(
                    in: CGRect(x: margin, y: cursorY, width: contentWidth, height: ceil(bounding.height) + 2),
                    withAttributes: attrs
                )
                cursorY += ceil(bounding.height) + spacingAfter
            }

            beginNewPage()

            // Title & Shift Header
            let headerTitle = isVi
                ? "\(options.salonName) — Báo Cáo Ca Làm Việc"
                : "\(options.salonName) — Shift Report"
            drawLine(headerTitle, font: titleFont, color: espresso, spacingAfter: 4)

            if let addr = options.salonAddress?.trimmingCharacters(in: .whitespacesAndNewlines), !addr.isEmpty {
                drawLine(addr, font: bodyFont, color: muted, spacingAfter: 6)
            } else {
                cursorY += 4
            }

            let metaLine = isVi
                ? "Ngày: \(summary.shiftDate)  |  Trạng thái: \(statusLabel)  |  Mã ca: \(summary.shiftSessionId)"
                : "Date: \(summary.shiftDate)  |  Status: \(statusLabel)  |  Session: \(summary.shiftSessionId)"
            drawLine(metaLine, font: bodyFont, color: muted, spacingAfter: 10)

            let clientsText = isVi
                ? "Tổng số khách phục vụ: \(summary.servedClientsCount)  |  Tổng điểm: \(QueueMath.formatTenths(summary.totalTenths)) pts"
                : "Served Clients: \(summary.servedClientsCount)  |  Total Points: \(QueueMath.formatTenths(summary.totalTenths)) pts"
            drawLine(clientsText, font: headingFont, color: espresso, spacingAfter: 4)

            if !options.omitDollarValues {
                let revFormatted = String(format: "$%.2f", Double(summary.totalRevenueCents) / 100.0)
                let revLine = isVi ? "Tổng doanh thu: \(revFormatted)" : "Total Revenue: \(revFormatted)"
                drawLine(revLine, font: headingFont, color: espresso, spacingAfter: 12)
            } else {
                cursorY += 8
            }

            // Per-Technician Totals
            drawLine(isVi ? "Tổng kết theo thợ" : "Technician Totals", font: headingFont, color: espresso, spacingAfter: 6)
            if summary.techTotals.isEmpty {
                drawLine(isVi ? "(Chưa có lượt dịch vụ)" : "(No credited turns)", font: bodyFont, color: muted, spacingAfter: 10)
            } else {
                for row in summary.techTotals {
                    let rowText = isVi
                        ? "• \(row.displayName): \(row.turnCount) lượt — \(QueueMath.formatTenths(row.totalTenths)) pts"
                        : "• \(row.displayName): \(row.turnCount) turns — \(QueueMath.formatTenths(row.totalTenths)) pts"
                    drawLine(rowText, font: bodyFont, color: espresso, spacingAfter: 4)
                }
                cursorY += 8
            }

            // Chronological Event Log
            drawLine(isVi ? "Nhật ký sự kiện" : "Chronological Event Log", font: headingFont, color: espresso, spacingAfter: 6)
            if renderedEvents.isEmpty {
                drawLine(isVi ? "(Không có sự kiện)" : "(No events recorded)", font: bodyFont, color: muted, spacingAfter: 6)
            } else {
                for eventLine in renderedEvents {
                    drawLine("• \(eventLine)", font: bodyFont, color: espresso, spacingAfter: 4)
                }
            }
        }
    }

    /// Sanitizes an arbitrary filename string so characters like `/` or `..` cannot create nested paths or throw on write.
    public static func sanitizedFileName(_ rawName: String) -> String {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let replaced = trimmed.replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: "\\", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._- "))
        let filteredScalars = replaced.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        var result = String(filteredScalars).replacingOccurrences(of: "..", with: ".")
        while result.hasPrefix(".") {
            result.removeFirst()
        }
        result = result.trimmingCharacters(in: .whitespacesAndNewlines)
        if result.isEmpty {
            return "FairQ_ShiftReport.pdf"
        }
        return result.lowercased().hasSuffix(".pdf") ? result : "\(result).pdf"
    }

    /// Stages an exported PDF into an OS-backup-excluded temporary directory for Share Sheet export.
    public static func writeTemporaryPDF(data: Data, fileName: String, fileManager: FileManager = .default) throws -> URL {
        let dir = fileManager.temporaryDirectory.appendingPathComponent("FairQPDFExports", isDirectory: true)
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        var dirURL = dir
        var dirValues = URLResourceValues()
        dirValues.isExcludedFromBackup = true
        try dirURL.setResourceValues(dirValues)

        let safeName = sanitizedFileName(fileName)
        let fileURL = dir.appendingPathComponent(safeName)
        try data.write(to: fileURL, options: .atomic)
        var mutableFile = fileURL
        var fileValues = URLResourceValues()
        fileValues.isExcludedFromBackup = true
        try mutableFile.setResourceValues(fileValues)
        return fileURL
    }

    /// Removes all staged temporary PDF exports (called during Factory Reset).
    public static func cleanupTemporaryPDFs(fileManager: FileManager = .default) {
        let dir = fileManager.temporaryDirectory.appendingPathComponent("FairQPDFExports", isDirectory: true)
        guard fileManager.fileExists(atPath: dir.path) else { return }
        do {
            try fileManager.removeItem(at: dir)
        } catch {
            NSLog("[FairQ PDF] Failed cleaning up temporary PDFs: %@", error.localizedDescription)
        }
    }
}
