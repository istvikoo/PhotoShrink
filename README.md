# PhotoShrink

A small native macOS app that shrinks photos to a given number of **megapixels** and saves them as **HEIC**, JPEG or the original format.

[Українською ↓](#українською)

<p align="center"><img src="docs/screenshot.png" width="600" alt="PhotoShrink window"></p>

## Features

- Set the target size in megapixels (presets 2 / 5 / 8 / 12 / 24 or any value)
- Save as HEIC, JPEG or keep the original format, with adjustable quality
- Drag & drop photos or whole folders (also onto the Dock icon)
- Keeps EXIF metadata (date, camera, GPS) and file dates, and applies rotation correctly
- Never upscales and never overwrites originals: results go to a `Compressed` folder or a folder you pick
- Makes no copy when it wouldn't be smaller than the original, unless you resize, convert to JPEG or remove metadata
- English and Ukrainian interface
- Skips multi-frame images and multi-page files to avoid losing content
- Verifies signed GitHub Releases before unpacking updates
- Universal app (Apple Silicon + Intel), macOS 13 or later, no dependencies, uses only Apple's ImageIO

## Install

1. Download `PhotoShrink-x.y.z.zip` from [Releases](../../releases/latest) and unzip it.
2. Move `PhotoShrink.app` to **Applications**. Auto-update only works from there.
3. The app isn't notarized by Apple, so on first launch macOS will block it.
   Open **System Settings → Privacy & Security** and click **Open Anyway**, or run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/PhotoShrink.app
   ```

## Build from source

Needs only the Xcode Command Line Tools (`xcode-select --install`):

```bash
./build.sh            # → build/PhotoShrink.app
```

Run `./Tests/check.sh` to check compression, queue state, saving to memory cards (exFAT) and update signatures using temporary files and a small temporary disk image.

## Publish a release

Keep a secure backup of `~/.config/PhotoShrink/release.key` outside the repository. The release script signs the zip with that key and publishes the detached `.zip.sig`. To use another key location, set `PHOTOSHRINK_RELEASE_KEY`. Existing installations with signature verification trust the public key in `Resources/release.pub`. A different key requires a trusted migration or manual installation.


```bash
./release.sh 1.1.0
```

This runs the checks, bumps the version, builds, zips, tags, pushes and creates a GitHub release using `gh`.
Installed copies see the new version on their next launch (they check at most every 6 hours) or via **Check for Updates…**.

## License

[MIT](LICENSE)

---

## Українською

Маленька програма для macOS, яка зменшує фото до заданої кількості **мегапікселів** і зберігає їх у **HEIC**, JPEG або в початковому форматі.

- Розмір у мегапікселях (кнопки 2 / 5 / 8 / 12 / 24 або будь-яке число)
- HEIC / JPEG / як оригінал, регулювання якості
- Перетягування фото або цілих папок
- Зберігає метадані (дата, камера, GPS) і дати файлів
- Не збільшує фото й не перезаписує оригінали
- Не створює копію, якщо вона не менша за оригінал (крім зменшення розміру, конвертації в JPEG або видалення метаданих)
- Українська та англійська мови
- Пропускає багатокадрові та багатосторінкові файли
- Перевіряє підпис оновлень із GitHub Releases перед розпакуванням

**Встановлення:** завантажте zip з [Releases](../../releases/latest), перемістіть `PhotoShrink.app` у «Програми».
Під час першого запуску macOS заблокує програму, бо вона не нотаризована Apple. Відкрийте **Системні параметри → Приватність і безпека** і натисніть **Все одно відкрити**.
