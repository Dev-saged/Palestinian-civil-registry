# السجل المدني الفلسطيني — خريطة المستودع (Flutter)

إعادة بناء التطبيق الحالي (`app.py` v5.2.0 + `static/index.html` v3.5، بايثون + HTML داخل أداة تغليف)
كتطبيق أندرويد أصلي بـFlutter. الأصل محفوظ للقراءة في `Dev-saged/sajed-brain/projects/civil-registry/`.

## الميزات ← الملفات
- العلامة والألوان: `lib/config/brand_config.dart` (منقولة من `CONFIG.palette` في index.html v3.5) · الثيم: `lib/config/app_theme.dart` · التحويل: `lib/config/oklch.dart`
- تطبيع الأسماء العربية (`fold`, `skey`, `spaceVariants`, `familyKey`, `latinDigits`): `lib/core/arabic.dart` ← منقولة حرفياً من `app.py`، واختبارها `test/arabic_test.dart` يقارن بمخرجات بايثون نفسها
- الهيكل والتنقل (خمس وجهات + ترس الإعدادات): `lib/ui/shell/app_shell.dart`
- محرك الوحدات: `lib/schema/module_schema.dart` + `lib/ui/engine/generic_list.dart`, `generic_detail.dart` — جاهز لشاشات النتائج والمفضلة وعيّنات الجودة في المراحل القادمة
- الحركة: `lib/ui/motion/` (StaggeredEntrance, PressScale, Skeleton, AnimatedNumber, Haptics, MotionSpecs)
- الأيقونات: `lib/ui/icons/app_icons.dart` (عائلة واحدة، شبكة 24، سماكة 1.8؛ أُضيف star, kinship, stats, shield, tree)
- التحديث: `lib/update/` + `native/android/*.kt`
- صور الشاشات: `test/screens_test.dart` ← فرع `screens`
- البناء: `tools/bootstrap.py` + `.github/workflows/build.yml`

- الواجهة (v0.5.x): نسخة index.html v3.5 — `lib/ui/v35/kit.dart` + `V35` في `app_theme.dart`؛ لقطات البيانات `test/data_screens_test.dart`.

- الاستعلامات الثقيلة: `RegistryController.runHeavy` (عزلة ثانية)؛ السريعة: `run`. عمليات البحث الأخيرة: `AppStore.recent`.

## قرارات
- **الواجهة أساسها `index.html` v3.5 نفسها**، تُطوَّر وتُرتَّب وتُخفَّف — لا تصميم مخترع. (قرار ساجد 2026-12-26 بعد رفضه ثلاثة اتجاهات جديدة.)
- **لا حماية ولا تشفير:** يبقى قرار `DECISIONS.md` — بلا قفل وكل البيانات ظاهرة، والقاعدة محلية على هاتف ساجد بلا إنترنت. المستودع خاص، ولا بيانات حقيقية في Git أو APK أو Releases أو الاختبارات.
- الخط IBM Plex Sans Arabic **مرفق في `assets/fonts`**، لا من Google Fonts: الواجهة القديمة كانت تسقط لخط النظام بلا إنترنت.
- `sqlite3_flutter_libs` **لا يُستعمل**: pub.dev يصفه بـ«Not used anymore» وآخر إصدار له `0.6.0+eol`. طبقة القاعدة في المرحلة 1 تستعمل `package:sqlite3` 3.x.
- `PRAGMA mmap_size=0` إلزامي، و`ANALYZE` بعد أي تغيير كبير في القاعدة (خفّض علاقات الشخص من 4000–7600ms إلى أقل من 2ms).
- رقم الهوية نص من 9 خانات بأصفار بادئة؛ خانة التحقق **علامة في لوحة الجودة لا شرط قبول**.

- **التجهيز على الهاتف (v0.2.0):** `lib/data/` — `db_assembler` يجمع ملفاً واحداً أو أجزاء (ترتيب طبيعي) أو `.gz` بالتدفق، و`prepare_engine` منقول عن `optimize_db.py` بدفعات rowid قابلة للاستئناف (`_AppPrep`)، ويتخطّى ما أُنجز فتمرّ القاعدة المحضّرة في ثوانٍ. لا VACUUM على الهاتف. العمل في عزلة (`prep_runner`).
- الأيقونة: تطوير أيقونة ساجد الأصلية (`assets/icon/source.png`) عبر `tools/make_icon.py` — لا تصميم بديل.

## Solved bugs (never reintroduce)
- أيقونة التبويب المحدد شبه مخفية: Material يلوّنها بـonSecondaryContainer غير المعرَّف في لوحتنا؛ `iconTheme` صريح في `app_theme.dart`.
- (من المشروع الأصلي) جلب العلاقات دفعة واحدة يستنزف ذاكرة الهاتف — المعالجة صفاً صفاً مع نقاط استئناف.
- (من المشروع الأصلي) بناء FTS بلا WAL يعطي `database is locked`.

## Open issues
- لم يُشغَّل `flutter analyze` ولا `flutter test` محلياً: لا Flutter في بيئة الجلسة. أول تشغيل CI هو التحقق الفعلي.
- `tools/ui_audit.py` و`tools/screens.py` مذكوران في CLAUDE.md و`build.yml` وغير موجودين في القالب (خطوة الصور `continue-on-error`).
- التحديث داخل التطبيق يحتاج Release عاماً؛ في مستودع خاص يعود GitHub بـ404.
- iOS: المجلد يُولَّد ولا يُبنى في CI قبل إعداد runner ماك.
