# PESI Backend

REST API for the PESI coordinator, client and admin applications. Built with Node.js, Express and MongoDB/Mongoose.

## Setup

1. Install Node.js LTS and MongoDB.
2. Copy `.env.example` to `.env`; replace `<db_username>` and `<db_password>` in `MONGO_URI` with your Atlas database credentials (URL-encode special characters), and provide private random values for the secrets. `ENCRYPTION_KEY` must be exactly 32 characters.
3. Install and start:

```powershell
npm install
npm run dev
```

If startup reports that the configured port is already in use, stop the other backend process (for example, with `Ctrl+C` in its terminal) or set `PORT` in `.env` to another available port, such as `4001`.

Application code is organized at the backend root: `Models/`, `Routes/`, `Controllers/`, `Services/`, `Middleware/`, `Config/`, `Utils/`, and `Validations/`. Controllers currently use Mongoose models directly; add a repository layer only when shared query logic or testing needs justify it. `app.js` configures Express, while `server.js` starts the HTTP server and connects to MongoDB.

If Node.js cannot resolve the Atlas SRV record (`querySrv ECONNREFUSED`), set `DNS_SERVERS=8.8.8.8,1.1.1.1` in `.env`. This configures DNS only for the backend Node.js process; DNS queries go to Google and Cloudflare.

Admin referral codes, sign-in OTPs, coordinator document reminders, and client call reminders are emailed over SMTP. For Gmail, set `SMTP_HOST=smtp.gmail.com`, `SMTP_PORT=587`, `SMTP_SECURE=false`, `SMTP_USER` to the sending Gmail address, and `SMTP_PASS` to a Google App Password (not the account password); optionally set `SMTP_FROM`. Keep credentials private. Gmail has daily sending limits. Email actions report delivery/configuration failures, and delivery attempts are recorded in the admin email log.

Coordinator and client password resets send a six-digit email code that expires after five minutes and permits up to three verification attempts.

Registration step 1 collects the coordinator's required personal details, including father's name, date of birth, gender, marital status, blood group, emergency contact number, and permanent and communication addresses. It also generates a memorable login ID from the applicant's name and mobile number; the ID is returned with the `registrationToken`. Provide the token as `registrationToken` when completing registration with the referral code. Admin two-factor OTP responses also include a development-only OTP when `NODE_ENV` is not production.

## API conventions

API prefix: `/api/v1`. The unversioned `/api` prefix is also supported for compatibility with existing mobile builds. Responses use `{ success, message, data }`; errors use `{ success:false, message, code, errors? }`. List routes accept `page`, `limit` (default 20, max 100), and supported search/filter parameters. Send access tokens as `Authorization: Bearer <accessToken>`.

Public liveness probe: `GET /health`. `GET /health/ready` returns 200 only while MongoDB is reachable; use it for readiness checks, not liveness.

## Endpoint overview

| Area | Routes |
|---|---|
| Public config | `GET /config/options` |
| Auth | `POST /auth/login`, `/auth/verify-otp`, `/auth/password-reset/request`, `/auth/password-reset/complete`, `/auth/refresh`, `/auth/logout`, `/auth/change-password`, `/auth/client-register`, `/auth/register/media`; `GET /auth/me` |
| Coordinator registration | `POST /auth/register/step1`, `/register/contacts`, `/register/complete`, `/register/documents/:type`; `GET /auth/register/status`, `/register/documents` |
| Coordinator | `GET /coordinator/dashboard`, `/id-card`, `/profile`, `/scope`, `/contacts/sync-logs`, `/documents`, `/credentials`, `/share-requests`, `/clients`; `POST /coordinator/contacts/sync`, `/documents/:type`, `/share-requests`, `/live-location/start`, `/live-location/update`, `/live-location/stop`, `/profile/photo`; `PATCH /coordinator/location`; `GET/DELETE /coordinator/profile/photo`; `GET /coordinator/documents/:type/file`, `/credentials/:key/file` |
| Coordinator clients | `POST/GET /coordinator/clients`, `GET/PATCH /coordinator/clients/:id` |
| Client portal | `GET /client/home`, `/proposal`, `/shared-documents`; `POST /client/call-slot-request`; `GET /client/shared-documents/:key/file` |
| Admin dashboard | `GET /admin/dashboard/summary`, `/action-queue`, `/funnel`, `/health`, `/live-locations` |
| Admin referrals | `GET /admin/referrals/requests`, `/referrals`; `POST /admin/referrals`, `/referrals/:coordinatorId/issue`, `/referrals/:id/revoke` |
| Admin coordinators | `GET /admin/coordinators`, `/coordinators/:id`; `PATCH /admin/coordinators/:id/status`; `POST /admin/coordinators/:id/documents/:type/verify` or `/reject`, `/coordinators/:id/remind`; `GET /admin/coordinators/:id/documents/:type/file` |
| Admin clients | `GET /admin/clients`, `/clients/:id`; `PATCH /admin/clients/:id/direct-deal`, `/call`, `/proposal` |
| Admin shares | `GET /admin/shares`; `POST /admin/shares/:id/approve` or `/reject` |

`PATCH /coordinator/location` accepts `{ "latitude": number, "longitude": number }` from an authenticated coordinator. It replaces that coordinator's previous location snapshot; the server records the capture time and does not retain a location history.

Client self-registration may include `deviceDataConsent: true`, `contacts`, and `location`. With consent, the server saves the client's registration location and deduplicated contacts in MongoDB, and returns a 30-day registration media token for uploading eligible accessible photos and documents to Cloudinary through `POST /auth/register/media`. Each uploaded file is linked to the client record in MongoDB; uploads are idempotent by upload ID. Requests without device-data fields remain supported for older clients.

Live location is a separate, coordinator-controlled opt-in. `POST /coordinator/live-location/start` requires `{ "consent": true, "location": { "latitude": number, "longitude": number } }`; updates use `POST /coordinator/live-location/update` with the coordinates, and `POST /coordinator/live-location/stop` clears the active location. `GET /admin/live-locations` is admin-authenticated and returns only currently active coordinator locations. These live sessions are held in backend memory, not MongoDB, and expire after 90 seconds without an update. The coordinator app sends updates about every 30 seconds while sharing is enabled; this does not change automatic media backup.

| Admin email | `GET /admin/email/triggers`, `/email/logs`; `POST /admin/email/triggers/:key/send` |
| Admin company credentials | `GET /admin/company-credentials`; `PUT /admin/company-credentials/:key`; `GET /admin/company-credentials/:key/reveal` |
| Admin direct deals | `GET/POST /admin/direct-deals`, `PATCH/DELETE /admin/direct-deals/:id` |
| Admin settings | `GET/PATCH /admin/settings` |

`POST /coordinator/clients` creates a client profile only; it does not create login credentials or reserve the mobile number or email. That person can later self-register as a client, which creates a separate account and profile. Once a person has registered for either the coordinator or client role, registration for the other role with the same phone number or email is rejected.

With the local storage provider, uploaded files are stored privately under `uploads/`, never served statically, and retrieved only through authenticated routes.

To store uploads in Cloudinary, set `STORAGE_PROVIDER=cloudinary` and `CLOUDINARY_URL=cloudinary://<api_key>:<api_secret>@<cloud_name>` in the backend's local `.env`. Admin company credential uploads always use Cloudinary and require `CLOUDINARY_URL`; the returned secure URL and private storage key are saved with the credential in MongoDB. Other uploads continue to follow `STORAGE_PROVIDER`. Cloudinary uploads use authenticated delivery; the backend serves files only after its existing authorization checks. Use rotated credentials and never commit `.env`.

## Notes

- All timestamps are managed by Mongoose in UTC.
- MongoDB collection schemas and query indexes are defined in `Models/`. Startup provisions required indexes even when their collections are missing, so a fresh or reset database can start cleanly. Apply index changes through a reviewed deployment step; avoid `syncIndexes()` in production unless dropping undeclared indexes is intentional.
- Users, coordinators, clients, and share requests are separate BSON documents joined by ObjectId references. Uploaded file bytes stay in the configured storage provider; MongoDB keeps their storage key and metadata.
- New coordinator-created and independently registered client profiles require a mobile number and email. Gender and contact-privacy settings remain optional.
- Refresh tokens are one-way hashed in MongoDB and rotate on refresh.
- Company credentials are encrypted with AES-256-GCM; coordinator-facing routes only return masked values.
