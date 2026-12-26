# Installing NoupiMiam on a new phone

NoupiMiam isn't on the Play Store: you install the app file (`NoupiMiam.apk`, about 60 MB) yourself.

**Needs:** an Android phone with Android 7.0 or newer (almost every phone from 2017 on). It doesn't work on iPhone.

## 1. Put the APK on the phone

Use one of these:
- **Claude app:** open this conversation on the new phone and tap the `NoupiMiam.apk` file to download it.
- **Google Drive, or an email to yourself:** upload the APK from your old phone or computer, then download it on the new phone.
- **USB cable:** connect the phone to a computer, choose "File transfer" on the phone, and copy the APK into `Download`.

The APK isn't in the GitHub repository (the `build/` folder isn't saved there). To get it from Godot instead, open the project in the Godot Android editor and use *Project → Export → Android*.

## 2. Allow the install

1. Open the **Files** app (or **Downloads**) and tap `NoupiMiam.apk`.
2. Android says it blocks apps from this source: tap **Settings**, turn on **Allow from this source**, then go back.
   The menu names vary by brand. Look for **Install unknown apps** under *Settings → Apps → Special app access*, and allow the app you're opening the APK with (Files, Chrome, Drive…).
3. Tap **Install**.
4. **Google Play Protect** may warn that it doesn't know the developer. That's normal, because the app is signed with a personal debug key. Tap **More details → Install anyway**. If it offers to scan the app, you can accept or decline.

## 3. Play

Open **NoupiMiam** from the app list. The game opens on the level menu.

Afterwards you can turn **Allow from this source** off again for safety. The game stays installed.

## Updating to a newer version

Install the new APK over the old one, the same way. Your progress is kept.

If Android says **"App not installed"** or **"conflicts with an existing package"**, the new APK was signed with a different key. You then have to uninstall the old version first, which **erases the saved games**.

## Good to know

- **Saves:** they stay on the phone, inside the app. They don't move to the new phone, and uninstalling the app deletes them.
- **Sound and vibration:** use the "Son" button in the game. Vibrations also follow the phone's own settings.
- **Phone storage:** you can delete `NoupiMiam.apk` from Downloads once the game is installed.
