/*
PRD: Flock Off — Forum, Mapping, Privacy Tools
Version: 0.2 (Draft)
Owner: PM/Founder
Last Updated: 2025-10-17

GOAL
- Provide a civic engagement tool to document and discuss automated license plate readers (ALPR) and similar devices.
- Enable community to discover/map devices, discuss local policy, and pursue lawful privacy protections.

SCOPE
- Map: Show device pins, add/edit via user submissions, optional CSV seed, center on user.
- Forum: Lightweight public forum for threads/posts backed by CloudKit Public DB. Moderation and rate limiting.
- Privacy Tools: Opt-out letter generator, contact companies/officials, audit log.

NON-GOALS
- No harassment/brigading or automation for mass-contact.
- No scraping of third-party systems.
- No storing of sensitive personal data beyond what user explicitly provides.

SUCCESS METRICS
- DAU/WAU, # of legitimate submissions, thread activity, average response time in the forum, retention on privacy tools.

PRIVACY & SAFETY GUARDRAILS
- Redaction of faces/text in captured images.
- Respect platform rate limits; avoid harassment.
- Clear disclaimers on lawful behavior.

TECHNICAL OVERVIEW
- iOS app in SwiftUI with MapKit and CloudKit.
- Local JSON persistence for map pins; optional CSV seed (default.csv) at first run.
- CloudKit containers: Public DB for forum content; Private DB for user-local rate limiting.

FORUM PRD
- Entities
  - ForumThread: id, title, authorUserId, createdAt, lastActivityAt, isLocked
  - ForumPost: id, threadRef, authorUserId, body, createdAt, isDeleted
- UX
  - Forum Home
    - List of threads sorted by lastActivityAt desc
    - Search bar to filter by title
    - Pull-to-refresh
    - Empty state with CTA to create first thread
    - Error state with retry
    - Pagination (Load more)
    - New Thread sheet with title field and Create/Cancel
  - Thread View
    - List of posts (ascending by createdAt)
    - Composer at bottom with send button
    - Pull-to-refresh
    - Error banner
    - Loading indicator for initial load
  - Moderation
    - Locked badge on threads
    - (Future) Report content action
- API
  - ForumAPI.fetchThreads(cursor?) -> ([CKRecord], Cursor?)
  - ForumAPI.fetchPosts(threadId) -> [CKRecord]
  - ForumAPI.createThread(title, authorId) -> CKRecord
  - ForumAPI.addPost(thread, body, authorId) -> CKRecord
- Rate Limiting
  - Client-side cooldowns for sending posts/threads.

MAP PRD
- Map shows user location and camera pins
- Add pin with + button at center
- Drag to reposition pin; persist to JSON
- Center-on-me button
- Optional CSV seed on first run; log and continue if missing
- (Future) Cloud sync and dedupe

PRIVACY TOOLS PRD
- Opt-out form with PDF generation and audit log
- Contact company view with respectful guardrails

AUTHENTICATION
- Placeholder: Sign in with Apple button in Profile. (Future) Use ASAuthorizationAppleIDButton and store user id in Keychain.

ACCESSIBILITY
- Labels for key controls: Map tabs, Add pin, Center on my location, New Thread

RISKS
- CloudKit schema evolution and moderation needs
- Location permission declines may reduce UX quality

FUTURE ROADMAP
- Evidence submission flow with ML assistance
- Moderation dashboard
- Cloud sync for map pins
- App Intents for quick actions

*/

// This file is intentionally unused by the app runtime.
// It contains only documentation in comments so it won't affect compilation.

