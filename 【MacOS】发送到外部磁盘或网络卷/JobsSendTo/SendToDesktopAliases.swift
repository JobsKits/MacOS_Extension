//
//  SendToDesktopAliases.swift
//  JobsSendTo
//
//  Created by Jobs on 2026年12月1日，星期二.
//

import Foundation
import Darwin

enum SendToDesktopAliases {

    static func createOnDesktop(for sources: [SendToSource]) throws -> [String] {
        let desktop = try FileManager.default.url(for: .desktopDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: false)
        return try create(for: sources, on: desktop)
    }

    static func create(for sources: [SendToSource], on desktop: URL) throws -> [String] {
        let files = FileManager.default
        let directory = try SendToFilesystem.realURL(desktop)
        let stage = directory.appendingPathComponent(".JobsSendTo-\(UUID().uuidString)", isDirectory: true)
        try files.createDirectory(at: stage, withIntermediateDirectories: false,
                                  attributes: [.posixPermissions: 0o700])
        defer {
            try? files.removeItem(at: stage)
        }
        return sources.enumerated().compactMap { index, source in
            do {
                let stagedAlias = stage.appendingPathComponent("\(index).alias")
                try SendToFilesystem.validate(source)
                let data = try source.url.bookmarkData(options: [.suitableForBookmarkFile])
                try URL.writeBookmarkData(data, to: stagedAlias)
                try SendToFilesystem.validate(source)
                try publish(stagedAlias, for: source, on: directory)
                return nil
            } catch {
                return "\(source.url.path)\n\(error.localizedDescription)"
            }
        }
    }

    private static func publish(_ alias: URL, for source: SendToSource, on desktop: URL) throws {
        let fileExtension = ".alias"
        var name = source.url.lastPathComponent
        while name.utf8.count + fileExtension.utf8.count > Int(NAME_MAX) {
            name.removeLast()
        }
        if name.isEmpty {
            name = "Alias"
        }
        for number in 1...10000 {
            let candidate = SendToCopySession.availableName(name + fileExtension, number: number)
            let destination = desktop.appendingPathComponent(candidate)
            // Publish on the desktop volume without replacing an existing item, even across simultaneous clicks.
            if renamex_np(alias.path, destination.path, UInt32(RENAME_EXCL)) == 0 {
                return
            }
            let code = errno
            if code != EEXIST {
                throw SendToCoreError.system(SendToLocalization.text("desktopAliasFailed"), destination.path, code)
            }
        }
        throw SendToCoreError.rejected(SendToLocalization.text("desktopAliasFailed"))
    }
}
