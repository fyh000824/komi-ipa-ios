import Foundation

enum Format {

    /// 紧凑计数：1200 → 1.2k，3_400_000 → 3.4m
    static func compactCount(_ value: Int) -> String {
        let n = Double(value)
        if n >= 1_000_000 {
            return String(format: "%.1fm", n / 1_000_000)
        } else if n >= 1_000 {
            return String(format: "%.1fk", n / 1_000)
        }
        return "\(value)"
    }

    /// 文件大小
    static func fileSize(_ bytes: Int64?) -> String? {
        guard let bytes, bytes > 0 else { return nil }
        let unit: [String] = ["B", "KB", "MB", "GB"]
        var size = Double(bytes)
        var idx = 0
        while size >= 1024 && idx < unit.count - 1 {
            size /= 1024
            idx += 1
        }
        return String(format: "%.1f %@", size, unit[idx])
    }

    /// ISO8601 时间 → 相对描述
    static func relativeTime(_ iso: String?) -> String? {
        guard let iso, !iso.isEmpty else { return nil }
        let parser = ISO8601DateFormatter()
        guard let date = parser.date(from: iso) else { return nil }
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "刚刚" }
        let minutes = Int(interval / 60)
        if minutes < 60 { return "\(minutes) 分钟前" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours) 小时前" }
        let days = hours / 24
        if days < 30 { return "\(days) 天前" }
        let months = days / 30
        if months < 12 { return "\(months) 个月前" }
        let years = months / 12
        return "\(years) 年前"
    }
}
