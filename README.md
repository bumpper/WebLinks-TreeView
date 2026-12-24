# WebLinks TreeView

Turn your browser's exported bookmarks into a searchable folder tree, browse them beside a live preview, and save everything as **one interactive, self-contained HTML page** you can open offline or host on your own website.

WebLinks is a no-build static app: plain HTML, CSS, and JavaScript with no server, no account, and no dependencies. It runs from a web server or straight from disk via `file://`.

- **Live app:** https://radius.center/weblinks/weblinks.html
- **Help page:** https://radius.center/weblinks/help.html
- **How to export from each browser:** https://radius.center/weblinks/preview.html

Current version: **1.5.0** — see [Version history](#version-history) and the [version badge on the help page](https://radius.center/weblinks/help.html).

> WebLinks never modifies your browser's bookmarks. It works on an imported copy.

## Features

- **Import** the `.html` file that Chrome, Edge, Firefox, Brave, Opera, or Safari export, or Firefox's `.json` backup.
- **Folder tree** view of every bookmark and favorite, with expand/collapse for all folders at once.
- **Search** by name, address, or tag as you type.
- **Split-pane preview** &mdash; click a bookmark's name to show the page on the right; pop-out icons open it in a new tab.
- **Edit everything** through one Bookmark Properties dialog: rename, re-address, tag, convert between bookmark and folder, add separators, or delete.
- **Save as one HTML file** &mdash; `bookmarks.html` is a single interactive page containing your whole tree, ready to host, share, or keep as a backup.
- **Optional cloud sync** &mdash; keep the saved `bookmarks.html` in a OneDrive, Google Drive, pCloud, Proton Drive, or local folder up to date (Chromium-based browsers).
- **Dark mode**, a draggable divider between panels, and a collapsible left panel.
- **Private by default** &mdash; everything stays in your browser unless you save or sync a file.
- **Android app** &mdash; `weblinks.apk` packages the live site as a Trusted Web Activity (see [Android app](#android-app))
- **iOS app** &mdash; the gitignored `weblinks-ios/` project wraps the live site in a WKWebView for building `weblinks.ipa` on macOS (see [iOS app](#ios-app))
- **Self-host installer** &mdash; `INSTALL.sh` (macOS/Linux) and `INSTALL.ps1` (Windows) fetch the latest version from GitHub into a local web server (see [Self-host installer](#self-host-installer))

## Quick start

1. **Export your bookmarks from your browser.** Open the bookmark manager and choose *Export bookmarks* (or *Export favorites* in Edge). The app's right panel walks through each browser with screenshots.
2. **Upload the file.** Press **Choose File** in the right panel or drag the file onto the page. Both `.html` and Firefox `.json` files are accepted.
3. **Browse on the left, preview on the right.** Click folders to open them and bookmark names to preview pages. Use the pop-out icon to open a bookmark in a new tab.
4. **Save your work.** Press the download button in the left toolbar to get `bookmarks.html` &mdash; one interactive page you can open offline, put on a website, or re-upload here later.

Nothing inside WebLinks touches your real bookmarks or favorites. The tree you build lives in this browser's local storage, so **keep the downloaded `bookmarks.html` as your backup** &mdash; re-upload it any time to continue where you left off.

## Saving your bookmarks as one interactive HTML file

Pressing **Download bookmarks.html** produces a single self-contained web page that contains your entire tree.

| What you can do with the saved file | Details |
| --- | --- |
| Keep it on your computer | Double-click it like any web page. The tree, search, folder expand/collapse, editor, and dark mode all work offline. |
| Put it on a website | Upload the file to any web host or static site. Visitors get your curated bookmarks with no server code involved. |
| Share it | It is one portable file &mdash; attach it to an email or copy it to a USB drive and it still works. |
| Keep editing it | Upload the saved file back into WebLinks at any time, make changes, and download a fresh copy. |

Re-exporting from your browser and uploading that new file replaces the tree in WebLinks, so download the current tree first if you have edits you want to keep.

## Optional: keep your saved file in sync

The sync button connects WebLinks to a folder in a cloud drive (OneDrive, Google Drive, pCloud, Proton Drive) or any local folder, and keeps a `bookmarks.html` there in step with your edits.

- The first time, choose a provider, press **Choose folder&hellip;**, and pick the folder. The folder name is remembered.
- On later syncs the browser may ask permission to use the folder again &mdash; that is the security model, not an error.
- If both copies changed, the newer one wins and WebLinks reports which direction it went.
- Sync needs the File System Access API: desktop **Chrome, Edge, Brave, or Opera**. Firefox and Safari do not offer folder access; use **Download** instead.

Nothing is uploaded to Radius.Center. The file moves only between your browser and the folder you choose, through your cloud provider's own sync.

## Browser support

| Browser | Import &amp; preview | Cloud folder sync |
| --- | --- | --- |
| Chrome, Edge, Brave, Opera (desktop) | Yes | Yes |
| Firefox | Yes | Download manually |
| Safari | Yes | Download manually |
| Mobile browsers | Yes (layout adapts; divider is touch-draggable) | Not available |

Some sites forbid being displayed inside another page; if a preview stays blank, open the bookmark with its pop-out icon instead.

## Privacy

- Bookmarks are stored in this browser's local storage on this device only.
- The app makes no network requests for normal use, with one exception: when you add a bookmark for a site that hides its page title, WebLinks asks a public reader service (`api.microlink.io`, then `r.jina.ai`) for the title, so that address is sent to that service. You can always type the name yourself.

## Project structure

| File | Purpose |
| --- | --- |
| `weblinks.html` | App shell: split view, address bar, divider, sync dialog |
| `treeview.html` | Left panel: the bookmark tree, search, editor |
| `preview.html` | Right panel: import card and per-browser export instructions |
| `help.html` | Help page (quick start, controls guide, FAQ) |
| `bookmarks.js` | Shared parsing, rendering, standalone export, and sync helpers |
| `bookmarks.html` | Example/sample export used by the "Example File" link |
| `VERSION` | Current version number (source of truth) |
| `manifest.json`, `icons/` | Web app manifest and icons (PWA, Android and iOS wrappers) |
| `weblinks.apk` | Android app (Trusted Web Activity) |
| `INSTALL.sh`, `INSTALL.ps1` | Self-host installers for macOS/Linux and Windows |
| `img/` | Icons and screenshots used by the app |

The packaging build projects live inside this folder but are gitignored so they stay out of the public repo: `weblinks-android/` (TWA generator, Gradle build, signing keystore) and `weblinks-ios/` (WKWebView Xcode project for macOS).

## Development

There is no build step and nothing to install.

```sh
# serve locally (or just open weblinks.html from disk)
python -m http.server 8000
# then open http://localhost:8000/weblinks.html
```

Deploying means uploading the HTML, JavaScript, and `img/` assets to any static web server.

`weblinks.html` and `help.html` carry `app-version` meta tags matching `VERSION`; `help.html` shows the version as a badge at the top of the page.

## Version history

Versioning is semantic (`MAJOR.MINOR.PATCH`): new features bump the minor version, fixes and housekeeping bump the patch version. `VERSION` is the source of truth. On every update, the same number must be updated in all of these places:

1. `VERSION`
2. The **Current version** line at the top of this README (`Current version: **X.Y.Z**`) and a new row in the version history table
3. The version badge at the top of `help.html`, the `app-version` meta tags in `weblinks.html` and `help.html`, and `softwareVersion` in the `weblinks.html` JSON-LD
4. The Android `versionName` / `versionCode` (via `weblinks-android/build-apk.sh`, which reads `VERSION`) and the iOS build (via `weblinks-ios/build-ipa.sh` on macOS)

| Version | Date | Changes |
| --- | --- | --- |
| 1.0.0 | 2026-11-15 | First working release: split-frame bookmark tree with live preview, import of browser bookmark exports, standalone interactive `bookmarks.html` export |
| 1.1.0 | 2026-11-18 | Toolbar and URL-bar controls (Back, Home, Bookmark, Go), bookmark properties editor, cloud-folder sync, pop-out option, updated icon set, iOS frame-navigation fix |
| 1.2.0 | 2026-11-24 | Help button, smoother divider dragging, toolbar and mobile polish |
| 1.3.0 | 2026-12-06 | Help page (`help.html`), mobile display fixes |
| 1.4.0 | 2026-12-07 | README and SEO for `weblinks.html` and `help.html` (structured data, Open Graph, FAQ) |
| 1.5.0 | 2026-12-23 | Version tracking with `VERSION`; web manifest and icons; Android APK (`weblinks.apk`); iOS wrapper project; self-host installers (`INSTALL.sh` / `INSTALL.ps1`) |

Earlier versions are reconstructed from the repository history before versioning was introduced; 1.5.0 is the first release with an explicit `VERSION` file.

## Android app

`weblinks.apk` in this folder is an Android Trusted Web Activity (TWA) that opens the live app at <https://radius.center/weblinks/weblinks.html> full screen. It is versioned with the web app: `versionName` = `VERSION`, `versionCode` = `major*10000 + minor*100 + patch` (1.5.0 → 10500).

The build project lives in the gitignored `weblinks-android/` folder inside this one (kept out of the public repo because it holds the signing keystore). To repackage after a web update: bump `VERSION`, then run `weblinks-android/build-apk.sh` from Git Bash — it regenerates the TWA project, builds, aligns and signs the APK, verifies the signature, refreshes `weblinks-android/assetlinks.json` and copies the new `weblinks.apk` here. Publish `manifest.json`, `icons/` and `weblinks.apk` with the web files. The certificate SHA-256 in `weblinks-android/assetlinks.json` must be listed in `https://radius.center/.well-known/assetlinks.json` (merged alongside any existing entries) so Android opens the app standalone instead of in a browser tab.

To install: open <https://radius.center/weblinks/weblinks.apk> on the phone, or `adb install -r weblinks.apk`.

## iOS app

`.ipa` files can only be built on macOS with Xcode, so the build is skipped on Windows/Linux. The gitignored `weblinks-ios/` folder holds a checked-in Xcode project (a Swift WKWebView wrapper) that loads the live app full screen and hands bookmark exports (such as "Download bookmarks.html") to the iOS share sheet. On a Mac, run `weblinks-ios/build-ipa.sh` (requires Xcode; no XcodeGen needed) to produce `weblinks.ipa` here with the same version and build number scheme (currently 1.5.0, build 10500). The script builds an unsigned device IPA; sign it with Xcode or a sideloading tool to install. `weblinks.ipa` is added to this folder once it has been built on a Mac. On iPhone and iPad the web app can also be installed straight from Safari via **Share → Add to Home Screen** (it ships `manifest.json` and `icons/`).

## Self-host installer

`INSTALL.sh` (macOS and Linux) and `INSTALL.ps1` (Windows, run in PowerShell as Administrator) install the latest release from GitHub into a local web server folder named `weblinks`:

- Detects the OS and package manager, checks the pre-requirements — Git and a web server (Apache or Nginx on macOS/Linux, IIS on Windows; the app is static and needs no Node.js, PHP or database) — offers to install anything missing, and offers optional upgrades to the latest stable versions.
- Clones <https://github.com/bumpper/WebLinks-TreeView> at the latest commit (push new releases before running it) and copies the app files into `<web root>/weblinks`.
- `./INSTALL.sh --dry-run` or `.\INSTALL.ps1 -DryRun` shows what would happen without changing anything; `--yes` / `-Yes` accepts all prompts.

## License

MIT &mdash; see [LICENSE](LICENSE). Copyright (c) 2024 Radius1k.
