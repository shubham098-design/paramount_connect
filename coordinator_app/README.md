# PESI Flutter App

## Connecting to the backend

Start MongoDB and the API from `../coordinator_dashboard_backend` following its README, then run this app with the API URL:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4000/api/v1
```

`10.0.2.2` lets the Android emulator reach the development machine. For a physical device, use the machine's LAN IP instead, for example `http://192.168.1.20:4000/api/v1`, and allow port 4000 through the development firewall. For a deployed backend, pass its HTTPS URL using the same define.

Coordinator sign-up loads operating states and the selection limit from the backend's public configuration endpoint, so admin-managed settings in MongoDB appear in the registration form. Its two-step form saves progress locally (the password is not saved), and a submitted application resumes at referral verification until the admin issues a code. The backend generates a memorable login ID from the applicant's name and mobile number and displays it during referral verification.

The coordinator's **Add New Client** form loads the available package, target, and approved-location options from the API, then saves a client profile with `POST /coordinator/clients`. This does not create login credentials or reserve the phone number or email, so that person can later self-register as a client and get a separate account/profile. Once registered for the coordinator or client role, the same phone number or email cannot be used to register for the other role. Saved coordinator clients are loaded from MongoDB on the dashboard. The coordinator must be signed in, and the backend must be running.
