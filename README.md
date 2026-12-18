# KittyDraw Coach

A personal iOS project by [ngocchonzo](https://github.com/ngocchonzo).

Practice drawing on paper with 20 illustrated lessons in Shapes, At home, Outdoors, Animals, and Picture stories. Photograph your work, assess it against the lesson goal, and keep a private practice journal. Miu suggests what to try next based on your experience and latest self-check.

## Quick demo

Choose a lesson such as **My little house**, follow the steps, and add a photo of your drawing. Select **I did it!** or **I’ll try again**, then reopen the entry in **Journal**. You can complete this flow offline. Sharing a drawing, syncing a journal, and requesting feedback use the optional backend.

## Run in Xcode

1. Clone this repository and open `KittyDrawCoach.xcodeproj`.
2. Choose the **KittyDrawCoach** scheme and an installed **iPhone Simulator**. The app requires iOS 17 or later.
3. Press **⌘R**.
4. To test photo selection in the simulator, add a JPEG or PNG to the simulator with `xcrun simctl addmedia booted /path/to/drawing.jpeg` from Terminal. Finish the steps in a lesson and tap **Choose from Photos**. **Take a photo** is available on devices with a camera.
5. To run on a physical iPhone, select your device in Xcode and choose your team under the **KittyDrawCoach** target’s **Signing & Capabilities** settings. Use a unique bundle identifier if Xcode reports a conflict.

## Project structure

| Path | Responsibility |
| --- | --- |
| `KittyDrawCoach/KittyDrawCoachApp.swift` | SwiftUI app entry point |
| `KittyDrawCoach/Lessons.swift`, `LessonViews.swift`, `StudioViews.swift` | Lesson content, guided practice, and journal screens |
| `KittyDrawCoach/PracticeStore.swift` | Local journal files in Application Support |
| `KittyDrawCoach/DrawingFeedback.swift` | Feedback requests and responses |
| `KittyDrawCoach/Account.swift`, `Community.swift`, `DrawingDiscussion.swift` | Keychain credentials, sharing, and discussions |
| `backend/` | Node.js HTTP service, SQLite storage, and moderation tools |

## Features

- Choose an experience level during onboarding or change it from the Home screen.
- Explore 20 lessons, including four scenes that combine earlier drawings. Hide the picture for a memory challenge or use **Try another idea** on the last step for one of 40 creative prompts.
- Add a photo, check your drawing against the lesson goal, and get a tip if you need more practice.
- View and delete saved sessions in the journal. See how many sessions you completed for each skill.
- Drawing photos, self-checks, and feedback are saved in your local journal. From a saved entry, you can share its photo and lesson name with Community.

## Try drawing feedback

1. Install Node.js 22.13 or later. The backend uses built-in modules. The shared Xcode scheme starts the sample service automatically when running on the simulator if port 8790 has no responding service. To start it manually, run this from the repository root before launching the app.

   ```sh
   node backend/server.mjs --sample
   ```

2. Run the **Debug** build on the iPhone Simulator. Open a lesson, finish the drawing steps, add a photo, and tap **Get AI feedback**. The sample tip depends on the lesson, not the photo, and marked **Sample feedback**. It makes no external requests.
3. Tap **I did it!** or **I’ll try again** to save the session. If feedback has arrived, it is saved with the session and can be reopened from **Journal**.

## Enable live AI feedback

In your own terminal, set `OPENAI_API_KEY` in the backend process environment. Keep the key out of the iOS project. If you started the sample server in Terminal, stop it with **Control-C**. If Xcode started it, quit that server process in Activity Monitor after confirming its path, then run:

```sh
node backend/server.mjs
```

The service uses the OpenAI Responses API with `gpt-5-mini` by default. Set `OPENAI_MODEL` to change it to another model that supports image input and Structured Outputs. Live requests can incur API charges. Only tapping **Get AI feedback** or **Retry AI feedback** sends the drawing photo and lesson context. The supplied server does not write AI feedback requests to disk.

The supplied server listens on the local Mac. A physical iPhone or a Release build needs a properly deployed HTTPS feedback endpoint configured through the Xcode build setting `FEEDBACK_ENDPOINT`, including the `/feedback` path. The local server is intended for development. Add authenticated access and request limits before making a feedback service public.

## Try Community

1. Run **KittyDrawCoach** on the iPhone Simulator with **⌘R**. The Debug scheme starts the local Community server and sample AI feedback. Node.js 22.13 or later must be installed.
2. From **Journal**, open a saved drawing and choose **Share to Community → Share drawing → View in Community**.
3. To take down a post you shared, tap **Remove from Community** in the feed or on the journal entry.

The local server uses port 8790 and stores posts and accounts in `backend/data/community.sqlite`. If Community is unavailable, look at `backend/data/server.log` or run `node backend/server.mjs --sample` from the project folder. A physical iPhone or Release build uses an HTTPS endpoint configured via `COMMUNITY_ENDPOINT`, including the `/community` path.

Check the running service with `curl -fsS http://127.0.0.1:8790/health`. Expect `{"service":"kittydrawcoach"}`. If the port is already in use, check for an existing server before starting another instance.

## Account and journal sync

Open **Journal → Account** or **Community → Account**. Choose **Create account**, enter an email address and a unique password (12–128 characters), then confirm it. Sign out and use **Sign in** with the same credentials to test persistence. Both devices must use the same backend. The sample flag only affects drawing feedback. Accounts are persisted in SQLite.

Existing users can choose **Use an existing account key**, then **Add email and password → Link email**. This keeps the same account ID, journal, and posts. Linking permanently invalidates the previous key on every device.

The backend stores salted scrypt hashes and issues separate 30-day sessions. The app stores the session in Keychain. Signing out removes it locally and requests server revocation. If offline, server revocation may fail. Email ownership verification and password recovery are not implemented. Use test credentials for local development.

Run `node --test --test-concurrency=1 backend/*.test.mjs` for isolated account tests. The simulator now uses port 8790 so it can start the updated service even if an earlier version is still on 8789.

Choose **Sync journal → Sync now** to upload and restore journal entries. Sync includes photos, self-checks, and feedback. A deleted account entry is removed on other devices the next time they sync. Signed-out practice stays available on the device.

## Comments, likes, and reports

Tap the heart to like another drawing. Tap it again to remove the like. Open **Discussion**, write a comment, and tap **Post comment**. Community interactions work on this device before sign-in. **Top drawings** ranks posts by likes.

The local server operator can review reports from the project folder:

```sh
node backend/moderate.mjs list
node backend/moderate.mjs photo <report-id> > /tmp/reported-drawing.jpg
node backend/moderate.mjs hide <report-id>
node backend/moderate.mjs dismiss <report-id>
```

This local setup supports simulator demos and private testing. A public launch still requires hosting with HTTPS, production rate limits and account recovery, and a staffed moderation process.
