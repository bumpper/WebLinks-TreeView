# WebLinks TreeView

Turn your browser's exported bookmarks into a searchable folder tree, browse them beside a live preview, and save everything as **one interactive, self-contained HTML page** you can open offline or host on your own website.

WebLinks is a no-build static app: plain HTML, CSS, and JavaScript with no server, no account, and no dependencies. It runs from a web server or straight from disk via `file://`.

- **Live app:** https://radius.center/weblinks/weblinks.html
- **Help page:** https://radius.center/weblinks/help.html
- **How to export from each browser:** https://radius.center/weblinks/preview.html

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
| `img/` | Icons and screenshots used by the app |

## Development

There is no build step and nothing to install.

```sh
# serve locally (or just open weblinks.html from disk)
python -m http.server 8000
# then open http://localhost:8000/weblinks.html
```

Deploying means uploading the HTML, JavaScript, and `img/` assets to any static web server.

## License

MIT &mdash; see [LICENSE](LICENSE). Copyright (c) 2024 Radius1k.
