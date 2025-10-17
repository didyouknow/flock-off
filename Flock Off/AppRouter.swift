// PRD: App Routing & Global Environment
// Purpose: Centralize app-wide routing and role-based UI decisions.
// Scope: Minimal observable object to manage top-level route and user role.

import Foundation
import Combine

final class AppRouter: ObservableObject {
    enum Route { case tabs, onboarding, login }
    @Published var route: Route = .tabs
    @Published var currentUserRole: UserRole = .user
}

enum UserRole: String {
    case user, moderator, manager
}
