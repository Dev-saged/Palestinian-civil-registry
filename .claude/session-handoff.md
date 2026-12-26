# session-handoff — 2026-12-26 (المرحلة 0: هيكل المشروع)

## الحالة
- المستودع أُنشئ من `Dev-saged/android-template/flutter-template` وخاص.
- `lib/config/brand_config.dart`: الهوية الحقيقية منقولة من `CONFIG.palette` في `index.html` v3.5 (teal 900/800/700/600، brass، ورق #F4F1E9، حبر #16211E)، مُحوَّلة إلى OKLCH، بفاتح وداكن.
- الخط IBM Plex Sans Arabic في `assets/fonts` ومعلن في `pubspec.yaml`.
- `lib/core/arabic.dart`: نقل حرفي لـ fold / skey / space_variants / family_key من `app.py` v5.2.0، و`test/arabic_test.dart` يقارن بقيم أنتجتها دوال بايثون نفسها.
- الهيكل: خمس وجهات + ترس إعدادات، بحالات فارغة مصمَّمة. `shell_test.dart` و`screens_test.dart` حُدّثا.
- خمس أيقونات أُضيفت للعائلة: star, kinship, stats, shield, tree.

## القرارات
- الواجهة أساسها `index.html` v3.5، تُطوَّر لا تُستبدل (قرار ساجد، بعد رفضه ثلاثة اتجاهات مقترحة).
- يسقط كل قسم الحماية ويسقط تشفير القاعدة (قرارا ساجد في هذه الجلسة).
- طبقة القاعدة تؤجَّل للمرحلة 1، وتستعمل `package:sqlite3` 3.x لا `sqlite3_flutter_libs` المنتهي.

## مفتوح
- **لم يُشغَّل `flutter analyze` ولا `flutter test` محلياً** — لا Flutter في بيئة الجلسة. أول تشغيل CI هو التحقق.
- `app.py` v5.2.0 وصل وقُرئ كاملاً؛ `optimize_db.py` و`analyze_db.py` و`analyze_only.py` ما زالت ناقصة.
- لم تُقَس أي سرعة على القاعدة الحقيقية.

## التالي
المرحلة 1: استيراد ملف القاعدة والتحقق منه، مهمة النقل المتدفقة بالاستئناف، الفهارس وFTS5 وANALYZE، تقرير تطابق الأعداد.
