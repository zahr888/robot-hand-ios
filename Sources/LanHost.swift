import Foundation

/// True for hosts on a private network: 10/8, 172.16/12, 192.168/16, *.local, and IPv6 unique-local / link-local.
func isPrivateHost(_ host: String) -> Bool {
    let h = host.lowercased()
    if h.hasSuffix(".local") { return true }
    if h.contains(":") { return h.hasPrefix("fd") || h.hasPrefix("fc") || h.hasPrefix("fe80") }
    let parts = h.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
    guard parts.count == 4, parts.allSatisfy({ $0 != nil && $0! >= 0 && $0! <= 255 }) else { return false }
    let a = parts[0]!
    let b = parts[1]!
    return a == 10 || (a == 172 && (16...31).contains(b)) || (a == 192 && b == 168)
}
