# English with me

IELTS **Academic** **Reading** va **Writing** bo'yicha B2 darajadan Band 9 gacha bosqichma-bosqich o'rgatadigan dastur. Dastur interfeysi va barcha mashqlar to'liq ingliz tilida.

**Dizayn:** iliq och fon, oq yumaloq kartochkalar va to'q sariq (orange) asosiy rang, Inter shrifti (SIL Open Font License). Telefonda pastda suzuvchi menyu, Windows'da chap tomonda yon panel.

**Zoom:** har bir sahifadagi lupa tugmasi (yoki Windows'dagi yon panel) orqali 80% dan 180% gacha. Telefonda ikki barmoq bilan kattalashtirish, Windows'da Ctrl + / Ctrl − / Ctrl 0 ishlaydi. Tanlangan zoom saqlanib qoladi.

**O'rganish mexanikasi:**
- XP va kunlik maqsad (30/50/100/150 XP), darajalar (Level) va haftalik XP grafigi.
- Reading: savollar navigatori, taymer, matndagi so'zni bosib ma'nosini ko'rish, savol turlari bo'yicha tahlil va dalilni matnda ko'rsatish.
- Mashqlar: ketma-ket to'g'ri javoblar (combo), darhol izoh, natija va xatolar tahlili; xato javoblar "Mistake notebook"ga tushadi.
- Kartochkalar: 3D aylanish va Again / Hard / Good / Easy baholash (har biri keyingi takrorlash kunini ko'rsatadi).
- Darslar: qadamlar, Band 6–9 misollar zinapoyasi, asosiy xulosalar va "Mark as learned (+30 XP)".
- So'zlarni yulduzcha bilan saqlash va alohida takrorlash.
Android telefon va Windows kompyuterda ishlaydi (Flutter, bitta kod).

## Bosqichlar

| Bosqich | Maqsad |
|---|---|
| 1 | Band 6.0 → 7.0 |
| 2 | Band 7.0 → 8.0 |
| 3 | Band 8.0 → 9.0 |

## Bo'limlar

- **Reading:** IELTS Academic uslubidagi matnlar va barcha savol turlari: True/False/Not Given, Yes/No/Not Given, Matching Headings, Matching Information, Matching Features, Sentence Endings, Summary Completion, Sentence Completion, Multiple Choice. Har bir matnga 20 daqiqalik taymer beriladi. Javobni tekshirgach dalil matnda belgilanadi, paraphrase tushuntiriladi va taxminiy band ko'rsatiladi.
- **Writing:** essay topshirilmaydi, dastur yozishni o'rgatadi. Task 1 va Task 2 darslari band ladder misollari bilan (bir fikr Band 6, 7, 8 va 9 darajada) beriladi. Collocation, so'z shakllari, linking, hedging, xatolarni tuzatish va "yuqori band variantini tanlash" bo'yicha mashqlar darhol tekshiriladi.
- **Vocabulary & Collocations:** Task 2 mavzulari, Task 1 tili (trendlar, taqqoslash, jarayon, xarita) va akademik ifodalar. Har bir so'zda inglizcha ta'rif, collocationlar, misol va sinonimlar bor. Spaced repetition kartochkalari va 5 xil quiz (gapni to'ldirish, collocation, ma'no, sinonim, yozib berish) bilan yodlanadi.
- **Progress:** streak, o'zlashtirilgan so'zlar, Reading natijalari, o'rganilgan darslar va mashqlar.

## Kontent

Barcha kontent `app/assets/content/` papkasida, JSON formatda. Dastur har bir papkadagi barcha `.json` fayllarni o'qiydi:

- `vocabulary/`: mavzular va so'zlar
- `reading/`: matnlar va savollar
- `writing/`: darslar va mashqlar

Format `app/CONTENT_SCHEMA.md` faylida yozilgan. Har bir fayl `python3 app/tool/validate_content.py --all` bilan tekshiriladi. Kontent o'zimiz tomonimizdan yozilgan: Oxford/Cambridge lug'atlari so'z va collocation tanlashda yo'nalish sifatida ishlatiladi, ularning matnlari ko'chirilmaydi.

## Dasturni yuklab olish

Eng oxirgi versiya doim **Releases → latest** sahifasida turadi:

- Telefon: [english-with-me.apk](https://github.com/tolmasjon7-coder/my-professor-project/releases/download/latest/english-with-me.apk)
- Windows: [english-with-me-windows.zip](https://github.com/tolmasjon7-coder/my-professor-project/releases/download/latest/english-with-me-windows.zip) (zipni oching va `english_with_me.exe` ni ishga tushiring)

Har safar kod GitHub'ga yuklanganda **Actions → Build app** ikkala faylni avtomatik qayta yig'ib, shu sahifani yangilaydi.

## Dasturchilar uchun

```bash
cd app
flutter pub get
flutter test
flutter run            # ulangan telefon yoki Windows'da
```
