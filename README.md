# Squad Poster (iPhone / Flutter)

Flutter version of **Squad Poster Maker** converted from `SquadPoster (2).apk`, ready to build an iPhone `.ipa` in the cloud (GitHub Actions / Codemagic) and install from a **Windows laptop** using **Sideloadly**.

## Features Included
- All 5 poster templates (`Stadium`, `Royal Gold`, `Team Sheet`, `Neon Hex`, `Captain Hero`), 5 color themes, 5 embedded fonts, and sample assets working 100% offline.
- Direct iPhone photo library picking (`<input type="file" accept="image/*">`).
- Saving exported `2340x2560` PNG/JPG posters directly to the iPhone **Photos app** (`Squad Poster` album), with automatic iPhone **Share sheet** fallback if Photos permission is denied.
- Reliable local persistence (`squadposter_state.json`) so teams and player photos stay saved across restarts and updates.

---

## Windows Laptop se iPhone mein Install Kaise Karein (Step-by-Step)

Kyunki Apple ka rule hai ki `.ipa` file sirf **Mac** par compile hoti hai, is folder mein pehle se ek free **GitHub Actions (cloud Mac)** setup daal diya gaya hai:

### Step 1: Code GitHub par Upload Karein
1. [github.com](https://github.com) par free account banayein (agar nahi hai to) aur ek **New Repository** banayein (jaise `squad-poster-ios`).
2. Is `squad_poster_flutter` folder ke andar terminal/Git Bash khol kar ye commands chalayein:
   ```bash
   git remote add origin https://github.com/<YOUR-USERNAME>/squad-poster-ios.git
   git push -u origin main
   ```

### Step 2: `SquadPoster-unsigned.ipa` Download Karein
1. GitHub par apni repository ke **Actions** tab mein jayein.
2. **"Build Squad Poster iOS IPA"** workflow chal raha hoga (lagbhag 5–8 minute lagenge).
3. Green tick aane par us par click karein aur neeche **Artifacts** section se **`SquadPoster-unsigned-ipa`** zip download karke extract kar lein — andar **`SquadPoster-unsigned.ipa`** milegi.

### Step 3: Sideloadly se Windows se iPhone mein Install Karein
1. Windows laptop par **Sideloadly** install karein (aur Apple iTunes / Apple Devices driver installed rakhein).
2. iPhone ko USB cable se laptop se connect karein aur iPhone par **Trust This Computer** tap karein.
3. Sideloadly khol kar:
   - **IPA** box mein `SquadPoster-unsigned.ipa` select karein.
   - **Apple ID** mein apna free Apple ID daalein.
   - **Start** dabayein (pehli baar Apple ID password aur 2FA code maangega).
4. Install hone ke baad iPhone par **Settings → General → VPN & Device Management** mein jaakar apni Apple ID par tap karke **Trust** karein.

> **Note:** Free Apple ID se install ki gayi app **7 din** tak chalti hai — 7 din baad bas Sideloadly se dubara **Start** dabana hota hai (aapka saved squad data delete nahi hoga agar same Apple ID aur app overwrite rakhein). Agar aapke paas paid Apple Developer account (\$99/year) hai, to App Store / TestFlight ke liye bina 7-day limit ke build kar sakte hain.
