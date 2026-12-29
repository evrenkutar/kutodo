@MainActor
protocol Vault {
    func read() throws -> Account?
    func write(_ account: Account?) throws
}
