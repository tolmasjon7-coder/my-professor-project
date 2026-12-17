# English with me

IELTS **Reading** va **Writing** bo'yicha B2 darajadan Band 9 gacha bosqichma-bosqich o'rgatadigan dastur.
Android telefon va Windows kompyuterda ishlaydi (Flutter, bitta kod).

## Bosqichlar

| Bosqich | Maqsad |
|---|---|
| 1 | Band 6.0 → 7.0 |
| 2 | Band 7.0 → 8.0 |
| 3 | Band 8.0 → 9.0 |

## Bo'limlar

- **Reading:** IELTS uslubidagi matnlar (True/False/Not Given, Multiple Choice, Sentence Completion), har bir javobga dalil va paraphrase tushuntirishi. Telefonda "Passage | Questions" tablari, kompyuterda yonma-yon ko'rinish.
- **Writing:** Task 2 savollari, 40 daqiqalik taymer, so'z hisoblagich, avtomatik saqlash, 4 mezon bo'yicha self-check.
- **Vocabulary & Collocations:** mavzular bo'yicha so'zlar (ta'rif, o'zbekcha ma'no, collocationlar, misol, sinonimlar). Spaced repetition bilan takrorlash. Oxford va Cambridge lug'atlarida ochish tugmalari.
- **Progress:** o'zlashtirilgan so'zlar, Reading natijalari, yozilgan insholar, kunlik streak.

## Kontent

Barcha kontent `app/assets/content/` papkasida, JSON formatda:

- `vocabulary.json`: mavzular va so'zlar
- `reading.json`: matnlar va savollar
- `writing.json`: mezonlar, maslahatlar va savollar

Kontent o'zimiz tomonimizdan yozilgan. Oxford/Cambridge lug'atlari so'z va collocation tanlashda yo'nalish sifatida ishlatiladi, ularning matnlari ko'chirilmaydi.

## Dasturni yuklab olish

Har safar kod GitHub'ga yuklanganda **Actions → Build app** avtomatik ishga tushadi va ikkita fayl tayyorlaydi:

- `english-with-me-android`: telefonga o'rnatiladigan `.apk`
- `english-with-me-windows`: Windows uchun papka (`english_with_me.exe` ni ishga tushiring)

## Dasturchilar uchun

```bash
cd app
flutter pub get
flutter test
flutter run            # ulangan telefon yoki Windows'da
```
