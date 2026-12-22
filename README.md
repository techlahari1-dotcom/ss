# Sunrise Public School Portal

- `backend/` Node 22 API (MongoDB). 69 automated tests plus a loop test.
- `app/` Flutter app. Web build = Principal/Office, APK = Teacher/Parent.
- `.github/workflows/` tests, APK and web builds.

## Run backend tests
    cd backend && npm install && npm test && npm run test:loop

## Setup (you do these yourself; never paste secrets in chat)
1. **MongoDB Atlas**: create a free cluster, a database user, allow network access, copy the connection string.
2. **GitHub**: create a private repo, upload this folder. Repo Settings > Secrets and variables > Actions > Variables: add `API_URL` = your Railway URL (https://...up.railway.app).
3. **Railway**: New project > Deploy from GitHub repo, root directory `backend`. Variables: `JWT_SECRET` (24+ random chars), `MONGODB_URI`, `MONGODB_DB=sunrise`, `CORS_ORIGIN` (your GoDaddy site URL). Deploy; `/health` should answer ok.
4. **Demo data (once)**: in Railway shell run `SEED_PASSWORD='ChooseOne123' node src/seed-cli.js --reset`. All demo logins use that password. Users: principal, office, T01.., parents ADM-2301..
5. **APK**: GitHub > Actions > "Teacher + Parent APK" > Run workflow. Download `school-app-apk`, share via WhatsApp.
6. **GoDaddy**: Actions > "Principal + Office web build" > download `school-web-for-godaddy`. In cPanel File Manager open `public_html` (or a subdomain folder), upload the files from inside the zip. The app uses hash URLs, so no rewrite rules are needed.

## Notes
- The Flutter code could not be compiled in the authoring environment. The first GitHub build may show small errors; send the log and they get fixed.
- Change demo passwords after first login (Settings > Change password).
