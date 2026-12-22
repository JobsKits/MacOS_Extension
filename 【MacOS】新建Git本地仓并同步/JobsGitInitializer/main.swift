//
//  main.swift
//  JobsGitInitializer
//
//  Created by Jobs on 2026年12月21日，星期一.
//

#if os(OSX)
import AppKit
#endif

// 宿主没有主窗口和 NIB，需要在接收启动 URL 之前持有并注册代理。
private let appDelegate = AppDelegate()
NSApplication.shared.delegate = appDelegate
NSApplication.shared.run()
