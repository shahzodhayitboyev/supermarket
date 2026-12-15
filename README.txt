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
- 10 tagacha o'yinchi. Internet shart emas, hamma bitta hotspot/WiFi tarmoqda bo'lishi kerak.

RASMLAR: assets/ui/menu.jpg (menyu), assets/ui/splash.png (Godot o'rniga ishga tushish ekrani), assets/icons/ (ilova ikonkasi).

REYTING, LEVEL VA KLAN (Firebase)
- Level (lvl): javonga quti qo'yish +4 XP, tovar skanerlash +1, mijozga xizmat +10 (xato bo'lsa +3), do'kon yaxshilash +25.
  Level oshganda pul mukofoti beriladi. Ko'p o'yinchida har kim O'Z levelini oshiradi.
- Reyting: avval level, keyin supermarket yulduzi (mijozlar bahosi 1-5) hal qiladi. Menyu -> "Reyting va Klan" yoki o'yin ichida yuqoridagi tugma.
- Klan: 10 tagacha o'yinchi. Klan ochish / kod bilan qo'shilish / ro'yxatdan kirish / chiqish. Klan balli = a'zolar ballari yig'indisi.
- Do'kon yaxshilash (kompyuterda): tez yetkazish, mijozlar oqimi, reklama (daromad). Har kim o'z do'konini kuchaytiradi.
- Ko'p o'yinchi: 10 kishigacha bitta Hotspot/WiFi da (internet shart emas). Firebase faqat level/reytingni hisoblaydi.
- Oflayn: internet bo'lmasa level, klan va profil so'rovlari telefonda navbatda turadi, internet yonganida avtomatik yuboriladi.
- Sozlash: FIREBASE_SETUP.txt

KLAN YORDAMI (Firebase, internet kerak)
Klandagilar bir-biriga yordam beradi (Clash of Clans / Hay Day dagi "yordam so'rash" kabi):
1) Puli yetmay qolgan o'yinchi: kompyuterdan zakaz berayotganda pul yetmasa, "So'rash" oynasi o'zi ochiladi
   (yoki yuqoridagi "qo'l" tugmasi -> So'rash). Mahsulot va quti sonini tanlab klanga yuboradi (bir vaqtda 3 tagacha).
2) Puli bor klandosh: "qo'l" tugmasida qizil raqam chiqadi. "Yordam" bo'limida mahsulot RASMI, miqdori, summa va
   so'ragan odam ismi ko'rinadi. "TO'LASH" bosilsa: pul yechiladi, +10% rahmat bonusi va +15 XP beriladi.
3) So'ragan odamga tovar sariq zonaga 3 soniyada yetkaziladi, ikkala tomonga CHEK chiqadi (shtrix-kodli).
   Cheklar "Cheklar" bo'limida saqlanadi. "Reyting" bo'limida klandagi eng yaxshi yordamchilar ko'rinadi.
- Yordam faqat do'kon egasi uchun (yakka o'yin yoki xona egasi). Xonadagi omborchi-hamkasblar uchun yo'q.
- So'rov 24 soatdan keyin eskiradi; to'lanmagan so'rovni "Meniki" bo'limida bekor qilish mumkin.
- MUHIM: firestore.rules yangilandi - Firebase konsolida qayta Publish qiling (FIREBASE_SETUP.txt).
- Fayllar: scripts/aid.gd (server qismi, autoload "Aid"), scripts/aid_ui.gd (oyna va chek), scripts/prod_icon.gd (mahsulot rasmlari).

ADMIN
hayitboyevshax@gmail.com bilan kirgan akkaunt admin: yuqoridagi binafsha yulduz tugmasi -> pul, tovar (javonga/quti), level va XP berish.
Boshqa akkauntlarda tugma ko'rinmaydi. (Email Google yoki email+parol bilan kirilganda aniqlanadi.)
