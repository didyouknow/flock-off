//
//  Flock_OffApp.swift
//  Flock Off
//
//  Created by Garry Moyer on 10/17/25.
//

import SwiftUI

@main
struct Flock_OffApp: App {
    @StateObject private var appRouter = AppRouter()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appRouter)
        }
    }
}

