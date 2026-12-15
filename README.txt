SUPERMARKET (Godot 4.3)
1) Godot 4.3 da project.godot ni oching (birinchi ochilishda modellar import bo'ladi).
2) F5 - o'yinni ishga tushirish.
Boshqaruv: WASD yurish, E amal, G qutini tashlash, o'ng sichqoncha - kamera, g'ildirak - masofa.
Telefon: joystick + AMAL/TASH tugmalari, o'ng tomonda surib kamera.

ANIMATSIYA (scripts/character.gd): modelda tayyor animatsiya yo'q, shuning uchun hammasi kod bilan:
- yurish/yugurish sikli (oyoq, tizza, tovon, tos, tana, qo'l tebranishi)
- javondan tovar olish va savatga tashlash, kassada tovarni peshtaxtaga qo'yish
- kassir: skanerlash, pul/karta uzatish; mijoz: pul uzatish, qaytim olish, qo'l silkitish
- o'yinchi: cho'kkalab qutini ko'tarish, javonga qo'yish

GITHUB ACTIONS (.github/workflows/build.yml):
Repoga shu papkaning ichidagini (project.godot repo ildizida) yuklang. Actions -> "Build Supermarket" -> Run workflow.
Natijalar (Artifacts):
- Supermarket-windows-x64.zip              Windows (bitta .exe)
- Supermarket-linux-universal.tar.gz       Linux x86_64 + arm64 (run.sh o'zi tanlaydi)
- Supermarket-android-v7a-v8a.apk          Android: armeabi-v7a + arm64-v8a bitta APK
- Supermarket-android-x86_64.apk           Android: x86_64 (emulyator/planshet) alohida APK
- Supermarket-ios-unsigned.ipa             iPhone uchun IMZOSIZ .ipa (Sideloadly / AltStore / TrollStore bilan o'rnatiladi)
"v1.0" kabi tag (git tag v1.0) qo'yilsa, hammasi GitHub Release ga avtomatik qo'shiladi.
Android imzosi uchun (ixtiyoriy) repo Secrets: ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS.
Ular bo'lmasa har build uchun yangi kalit yaratiladi (yangilashda eski ilovani o'chirish kerak bo'ladi).

Modellar: supermarket by Pasha (CC-BY-4.0), Casual Man -RIGGED- by NABEEL619 (CC-BY-4.0).

KO'P O'YINCHI (oflayn, Hotspot / WiFi)
Menyu -> "Davom etish" yoki "Yangi o'yin" -> "Ko'p o'yinchi" -> lobbi.
- Xona egasi: "Xona ochish" bosadi, ekranda IP chiqadi, hamkasblar kelgach "O'yinni boshlash".
- Qolganlar: "Xonaga qo'shilish" - xona avtomatik topiladi, topilmasa IP ni qo'lda yozadi (hotspot odatda 192.168.43.1).
- Rollar: xona egasi - kassir (mijozlar, kassa, saqlash). Qolganlar - omborchi (zakaz, qutini olish/qo'yish/tashlash).
- 4 tagacha o'yinchi. Internet shart emas, hamma bitta hotspot/WiFi tarmoqda bo'lishi kerak.

RASMLAR: assets/ui/menu.jpg (menyu), assets/ui/splash.png (Godot o'rniga ishga tushish ekrani), assets/icons/ (ilova ikonkasi).
