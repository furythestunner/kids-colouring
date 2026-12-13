# Install Színező on the iPad (Windows, free Apple ID)

One-time setup, about 45 min. Source: the official AltStore Classic Windows guide
(https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows).

## A. PC setup
1. Install iTunes from the Microsoft Store (the current AltStore guide links the Store version). iCloud is not needed.
2. Download AltServer for Windows from https://altstore.io (AltStore Classic, Windows).
3. Unzip AltInstaller.zip and run Setup.exe.
4. Start menu: type AltServer, right-click it, choose Run as administrator. Allow private network access if asked.
5. Connect the iPad with the USB cable, unlock it, tap Trust (Megbízható).
6. Open iTunes and sign in with your Apple ID (Account > Sign In).
7. In iTunes, click the small iPad icon, tick "Sync with this iPad over Wi-Fi", click Apply.

## B. AltStore onto the iPad
1. Click the AltServer icon in the taskbar tray (bottom right, maybe under the ^ arrow).
2. Choose Install AltStore, then your iPad.
3. Type your Apple ID e-mail and password. They go to Apple only. Type a two-factor code if asked.
4. On the iPad: Settings (Beállítások) > General (Általános) > VPN & Device Management (VPN és eszközkezelés) >
   your Apple ID > Trust (Megbízható) > Trust.
5. On the iPad: Settings > Privacy & Security (Adatvédelem és biztonság) > Developer Mode (Fejlesztői mód) > on >
   Restart. After the restart, tap Turn On and type the passcode.
6. Open AltStore > Settings tab > sign in with the same Apple ID. Turn on Background Refresh.

## C. Install Színező
1. Hold Shift and click the AltServer tray icon. Choose Sideload .ipa, then your iPad.
2. Pick the file dist\Colouring-<number>.ipa from this folder.
3. Wait for the "Installation succeeded" notice. The rainbow icon appears on the iPad.

## Keep it working
- The signature lasts 7 days. AltStore renews it by itself when the iPad and the PC (AltServer running) are on the
  same Wi-Fi.
- Free Apple ID limit: 3 sideloaded apps on the iPad. AltStore counts as one, Színező as the second.
