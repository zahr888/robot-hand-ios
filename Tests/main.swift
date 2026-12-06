import Foundation

// Run in CI: swiftc Sources/LanHost.swift Tests/main.swift -o lanhost && ./lanhost
let cases: [(String, Bool)] = [
    ("192.168.1.5", true), ("10.0.0.1", true), ("172.16.0.1", true), ("172.31.255.1", true),
    ("172.32.0.1", false), ("172.15.0.1", false), ("192.169.0.1", false), ("8.8.8.8", false),
    ("mac.local", true), ("example.com", false), ("192.168.1", false), ("192.168.1.256", false),
    ("fd12::1", true), ("2001:db8::1", false),
]
var bad = 0
for (host, want) in cases where isPrivateHost(host) != want {
    print("FAIL", host)
    bad += 1
}
if bad > 0 { exit(1) }
print("isPrivateHost ok")
