# Prompt to Paste When Opening `EdgePhone` Workspace

Copy and paste this prompt into a new chat when you open `C:\Users\mason\Desktop\EdgePhone`:

---

We are building **Edge Phone**, the native iPhone SIP softphone and companion app for **Edge Networx**.

### Project Context
- **This iOS Workspace**: `C:\Users\mason\Desktop\EdgePhone` (starter SwiftUI + CallKit base is already here).
- **Laravel Backend Workspace**: `C:\Users\mason\Herd\edgeconnecet` (`https://edgenetworx.org`).
  - Users authenticate with their Edge Networx account (`username` / `password`).
  - SIP lines are stored in `services` (`type = 'sip'`, `meta_data` keys: `host`, `port`, `transport`, `extension`, `password`).
  - CUCM devices are in `cucm_devices` (`name`, `extension`, `cucm_userid`, `jabber_password`).
  - IAX blocks are in `blocks` (`prefix`, `host`, `label`, `enabled`).
  - Phone directory entries are in `directory_contacts`.
  - Support tickets use `daacreators/creators-ticketing`.

### Design & Theme
- Dark mode only (`#0d0d0f` / `#111827` surfaces) with electric blue/cyan accents (`#15adf9` and `#0049a8`).
- Clean Apple-style UI (`SwiftUI` + `CallKit` + `PushKit` for background VoIP calls).

### What We Need to Build Next
1. **Laravel Mobile API** (in `c:\Users\mason\Herd\edgeconnecet`, using Sanctum):
   - `POST /api/mobile/login` -> issue bearer token + return user profile
   - `GET /api/mobile/services` -> return user's SIP lines (`host`, `port`, `transport`, `extension`, `password`), CUCM devices, and IAX blocks for auto-provisioning
   - `GET /api/mobile/directory` -> searchable phone directory
   - `GET /api/mobile/tickets` & `POST /api/mobile/tickets` -> view/create tickets
   - `POST /api/mobile/voip-token` -> save iOS PushKit token for incoming call wakeups
2. **iOS App (`EdgePhone/`)**:
   - Wire `APIClient.swift` + Keychain token storage so signing in auto-provisions the user's SIP line.
   - Integrate a SIP SDK (`Linphone SDK / liblinphone` via Swift Package Manager or CocoaPods) into `CallManager.swift` with `CallKit` + `PushKit` for making/receiving calls.
   - Build out the **Keypad / Dialer**, **Recents**, **Directory**, **Lines**, and **Settings** tabs.

Let's start by building the Laravel `/api/mobile/*` endpoints in `c:\Users\mason\Herd\edgeconnecet` and connecting `APIClient.swift` here.
