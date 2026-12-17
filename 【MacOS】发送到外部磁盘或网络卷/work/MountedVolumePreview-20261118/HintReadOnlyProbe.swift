import Foundation

@main
enum HintReadOnlyProbe {
    static func main() throws {
        for path in CommandLine.arguments.dropFirst() {
            let proof = try SendToPersistentIO.proof(URL(fileURLWithPath: path))
            print("path=\(path) fsType=\(proof.fsType) hasUUID=\(proof.uuid != nil) hasEndpoint=\(proof.networkEndpoint != nil) hintPresent=\(proof.reconnectURL != nil) hintValid=\(SendToReconnectController.validatedReconnectURL(proof) != nil)")
        }
    }
}
