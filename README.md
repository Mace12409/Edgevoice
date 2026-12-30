# Edge Phone (iOS)

Native iPhone SIP Softphone & Edge Networx Companion App (`SwiftUI` + `CallKit` + `PushKit`).

## Architecture
- **Backend (`c:\Users\mason\Herd\edgeconnecet`)**: Laravel API (`/api/mobile/*`) using Sanctum bearer tokens to auto-provision each user's SIP lines (`host`, `port`, `transport`, `extension`, `password`), phone directory, and support tickets.
- **iOS App (`EdgePhone/`)**:
  - `EdgePhoneApp.swift`: App entry point (dark mode).
  - `Config/AppConfig.swift`: API base URL (`https://edgenetworx.org/api/mobile`).
  - `Models/Models.swift`: Codable models matching Edge Networx (`UserProfile`, `SipLine`, `DirectoryEntry`, `SupportTicket`).
  - `Services/APIClient.swift`: Async/await REST client for login, auto-provisioning, directory, and tickets.
  - `Services/CallManager.swift`: Apple `CallKit` skeleton ready to wire into `liblinphone` or `PJSIP`.
  - `Views/LoginView.swift` & `Views/DialerView.swift`: Edge Networx dark-mode (`#15adf9` / `#0049a8`) starter UI.

## Next Step
Open this folder (`Desktop\EdgePhone`) in Antigravity and paste the prompt from **`PROMPT.md`**.
