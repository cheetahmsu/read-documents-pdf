# Publishing Doc Scanner on the App Store: step by step

You have done these steps for the earlier apps, so this time **no new account and no new API key are needed**. Every step works on an iPhone in Safari (turn on "Request Desktop Website" if a page is missing buttons).

Store material:
- `store/appstore/STORE_LISTING.md`: name, subtitle, description, keywords, notes for the reviewer.
- `store/appstore/*.png`: 5 iPhone 6.3-inch screenshots (1206 × 2622).
- Support page and privacy policy in `docs/`, published with GitHub Pages (step 1).

Bundle ID: **`com.cheetahmsu.quettailieu`**.

## Step 1. Turn on GitHub Pages (support page and privacy policy)

1. Open https://github.com/cheetahmsu/read-documents-pdf/settings/pages
2. Source: **Deploy from a branch**. Branch: **main**, folder **/docs** → **Save**.
3. After 1–2 minutes, check that https://cheetahmsu.github.io/read-documents-pdf/privacy.html opens.

Note: once the repository is made private again, GitHub Pages only keeps working on a paid GitHub plan. If the privacy page goes away, Apple may flag it at the next review; the page would then need to move somewhere else.

## Step 2. Register the Bundle ID

1. Open https://developer.apple.com/account/resources/identifiers → **+** → **App IDs** → **Continue** → **App** → **Continue**.
2. Description: `Doc Scanner`. Bundle ID: **Explicit**, `com.cheetahmsu.quettailieu`.
3. No capabilities needed. **Continue → Register**.

## Step 3. Create the app in App Store Connect

1. Open https://appstoreconnect.apple.com → **Apps** → **+** → **New App**.
2. Platform: **iOS**. Name: `Doc Scanner: PDF Word Excel` (if taken, use the fallback in `STORE_LISTING.md`). Primary language: **English (U.S.)**. Bundle ID: `com.cheetahmsu.quettailieu`. SKU: `docscanner001`. User access: **Full Access**.

## Step 4. Add 4 secrets to the GitHub repository

Use the same 4 values you entered for the earlier apps (GitHub never shows a secret again, so take them from where you saved them: Team ID, Key ID, Issuer ID and the contents of the `.p8` file).

1. Open https://github.com/cheetahmsu/read-documents-pdf/settings/secrets/actions → **New repository secret**, and add:

   | Name | Value |
   |---|---|
   | `APPLE_TEAM_ID` | Team ID |
   | `ASC_KEY_ID` | Key ID |
   | `ASC_ISSUER_ID` | Issuer ID |
   | `ASC_KEY_P8` | full contents of the .p8 file (including the BEGIN/END lines) |

   The repository is public, but secrets stay hidden: nobody else can read them, and runs from forks can't use them.

   If you no longer have the `.p8` file: App Store Connect → **Users and Access → Integrations → App Store Connect API** → **+** to create a new key (role **Admin**), download it and use that.

## Step 5. Build and upload to TestFlight

1. Open https://github.com/cheetahmsu/read-documents-pdf/actions → **iOS to TestFlight** → **Run workflow** → **Run workflow**.
2. Wait about 15–25 minutes. A green check means done. If it is red, send the run link.
3. App Store Connect needs another 10–30 minutes to process the build. It then appears under **TestFlight**.

GitHub's Macs sometimes have long queues. If the run stays "Queued" and is cancelled after a while, just run it again later.

## Step 6. Try it with TestFlight

1. TestFlight → **Internal Testing** → add yourself to the group.
2. Open the **TestFlight** app on the iPhone and install **Doc Scanner**.
3. Try it: scan 2–3 printed pages, change filters, tap the text button to recognize text, then export PDF, Word and Excel and open the files.

## Step 7. Fill in the store page and submit

In App Store Connect → the app → version **1.0**:
1. **Screenshots**: upload the 5 images in `store/appstore/` to the **iPhone 6.3"** slot. (On GitHub, open each image → download button → save to Photos.)
2. **Promotional Text, Description, Keywords, Support URL**: copy from `STORE_LISTING.md`.
3. **Build**: tap **+** and pick the TestFlight build.
4. **App Information**: category **Productivity**, secondary **Business**, age rating (answer "No" to everything → 4+), copyright `2026 cheetahmsu`.
5. **App Privacy**: privacy policy URL `https://cheetahmsu.github.io/read-documents-pdf/privacy.html`; data collection **No, we do not collect data from this app** → **Publish**.
6. **Pricing and Availability**: **Free**; pick the countries (or all).
7. **App Review Information**: untick "Sign-in required", paste the review notes from `STORE_LISTING.md`, email cheetahmsu@gmail.com.
8. If asked about the **EU DSA trader status**: choose **not a trader**, as for the earlier apps.
9. **Add for Review → Submit for Review**. Apple usually answers within 1–2 days.

If it is rejected, send Apple's message word for word.

## After the app is live

Make the repository private again: https://github.com/cheetahmsu/read-documents-pdf/settings → bottom of the page, **Change repository visibility** → **Make private**.

## Later updates

Change `version: 1.0.0+1` in `pubspec.yaml` (for example to `1.0.1`), push to GitHub, and run **iOS to TestFlight** again. The build number follows the run number.
