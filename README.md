# Bulk VCF QR Code Creator

A small macOS app built for one specific problem: you have an Excel sheet full of contacts and you want to create business cards or just need a VFC QR code for each one, the kind that, when scanned, saves the person's details directly to the phone's contacts.

Doing this one by one is pure pain. This app does the whole sheet in one click.

---

## What it does

Drop in an Excel file (.xlsx), tell it which column is the first name, which is the phone number, and so on (or just use the embedded template). Pick a folder. Click generate. It creates a QR code file for every row in the sheet, named after the person, ready to print or share.

Each QR code encodes a proper vCard (the standard format that phones understand), so scanning it brings up a "Save to Contacts" prompt, not just raw text.

---

## Features

- Drag and drop your Excel file, or click to browse
- Works with multi-sheet workbooks , you can select which sheets to export and generate them all at once
- Column mapping is flexible , just type in the column letter for each field (A, B, C...)
- Export as SVG or PNG, at whatever size you need (pixels or centimetres)
- Colour picker for the QR code, useful if you're matching a brand palette. You can save colour schemes and reuse them
- Live preview of the QR code as you configure things, so you're not working blind.
- If you spot a mistake in the Excel file and fix it, there's a Reload button to re-read the file without losing your settings
- The app watches for file changes in the background and lets you know if the source was updated
- Greek and other non-Latin characters work correctly, including proper Title Case conversion for ALL CAPS data
- Comes with a ready-made Excel template if you don't have one yet

---

## Download

Go to the [Releases](../../releases) page and download the `.dmg` file. Open it, drag the app to Applications, and you're done.

> First launch: macOS may say the app is from an unidentified developer. Right-click the app → Open → Open anyway. This only happens once.

---

## Building from source

You need Xcode 15 or later and Swift 5.9+.

```bash
git clone https://github.com/pixelancerdesign/Bulk-VCF-QR-Code-Creator.git
cd Bulk-VCF-QR-Code-Creator
swift build -c release
```

To build the full `.app` bundle and DMG:

```bash
zsh build-dmg.sh
```

---

## The Excel file

The app expects a standard `.xlsx` file. The first row should be headers (it skips it automatically). Each subsequent row is one contact.

You don't need all fields , only map the columns you actually have. The rest will just be left empty in the vCard.

A template is available directly inside the app (click "Get Template" at the bottom of the drop zone).

---

## Supported contact fields

First name, last name, company, job title, work phone, mobile, email, address, city, state/region, zip code, country, website.

---

## License

MIT. Please give some credit, buy me a coffee or follow me on socials: https://www.behance.net/pixelancer

