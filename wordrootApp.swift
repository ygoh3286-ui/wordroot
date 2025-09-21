//
//  wordrootApp.swift
//  wordroot
//
//  Created by Home on 9/11/25.
//

import SwiftUI
import SwiftData

@main
struct WordrootApp: App {
    @StateObject var dataManager = WordDataManager()   // 전역 1회 생성

    var body: some Scene {
        WindowGroup {
            NavigationStack {                          // 반드시 NavigationStack 사용
                StudyMain()
            }
            .environmentObject(dataManager)            // 전역 공유 주입
        }
    }
}
