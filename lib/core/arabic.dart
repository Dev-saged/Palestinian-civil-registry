/// تطبيع الأسماء العربية — منقول حرفياً عن `fold` و`skey` و`space_variants`
/// و`family_key` في `app.py` v5.2.0، ليعطي الدارت نفس نتيجة بايثون حرفاً بحرف.
///
/// قاعدة ثابتة: الاسم يُعرض دائماً كما هو مسجّل في القاعدة. هذه الدوال للمقارنة
/// والبحث والتجميع فقط.
library;

const String _tashkeel =
    '\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652'
    '\u0653\u0654\u0655\u0670\u0640';

final RegExp _alef = RegExp('[\u0623\u0625\u0622\u0671]');

/// تُدمج مع الكلمة التالية: عبد الله ← عبدالله.
const List<String> compoundJoin = ['عبد', 'ابو', 'ابي', 'ابن', 'بن', 'ام', 'ذو'];

/// تُفصل عن الكلمة الملتصقة بها: عبدالله ← عبد الله.
const List<String> compoundSplit = ['عبد', 'ابو', 'ابي', 'ابن', 'ذو'];

/// لاحقة تُدمج مع ما قبلها وتُفصل عنه: فتح الله، سيف الدين.
const List<String> compoundTail = ['الله', 'الدين'];

/// حذف التشكيل، وتوحيد أ/إ/آ/ٱ ← ا، وى ← ي، وة ← ه.
String fold(String? s) {
  if (s == null || s.isEmpty) return s ?? '';
  var x = s;
  for (final t in _tashkeel.split('')) {
    x = x.replaceAll(t, '');
  }
  x = x.replaceAll(_alef, '\u0627');
  x = x.replaceAll('\u0649', '\u064A');
  x = x.replaceAll('\u0629', '\u0647');
  return x;
}

/// مفتاح مقارنة موحّد: fold + توحيد كراسي الهمزة + حذف كل المسافات.
/// عبدالله = عبد الله = عبد اللّه، وسيف الدين = سيفالدين.
String skey(String? s) {
  var x = fold(s ?? '');
  x = x.replaceAll('\u0626', '\u064A').replaceAll('\u0624', '\u0648').replaceAll('\u0621', '');
  return x.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).join();
}

/// صيغ المركّبات للنص المُطبَّع: الأصل، ثم صيغة مدموجة، ثم صيغة مفصولة.
List<String> spaceVariants(String? folded, {int limit = 4}) {
  final s = (folded ?? '').split(RegExp(r'\s+')).where((p) => p.isNotEmpty).join(' ');
  if (s.isEmpty) return const [];
  final out = <String>[s];
  final words = s.split(' ');

  final merged = <String>[];
  var changed = false;
  var i = 0;
  while (i < words.length) {
    if (i + 1 < words.length &&
        (compoundJoin.contains(words[i]) || compoundTail.contains(words[i + 1]))) {
      merged.add(words[i] + words[i + 1]);
      i += 2;
      changed = true;
    } else {
      merged.add(words[i]);
      i += 1;
    }
  }
  if (changed) out.add(merged.join(' '));

  final split = <String>[];
  changed = false;
  for (final w in words) {
    var handled = false;
    for (final pre in compoundSplit) {
      if (w.startsWith(pre) && w.length - pre.length >= 3) {
        split.add('$pre ${w.substring(pre.length)}');
        changed = true;
        handled = true;
        break;
      }
    }
    if (handled) continue;
    for (final tl in compoundTail) {
      if (w.endsWith(tl) && w.length - tl.length >= 2) {
        split.add('${w.substring(0, w.length - tl.length)} $tl');
        changed = true;
        handled = true;
        break;
      }
    }
    if (!handled) split.add(w);
  }
  if (changed) out.add(split.join(' '));

  final seen = <String>{};
  final res = <String>[];
  for (final v in out) {
    if (seen.add(v)) res.add(v);
  }
  return res.length > limit ? res.sublist(0, limit) : res;
}

/// مفتاح العائلة: يدمج «آل س» و«ال س» و«س» في عائلة واحدة.
String familyKey(String? name) {
  final k = skey(name);
  if (k.startsWith('ال') && k.length - 2 >= 3) return k.substring(2);
  return k;
}

/// القيم الفارغة في المصدر: '' و'-' و'0' تُعامل كفراغ.
bool isBlankField(String? v) {
  if (v == null) return true;
  final t = v.trim();
  return t.isEmpty || t == '-' || t == '0';
}

/// الأرقام العربية والفارسية ← لاتينية (كما في `_AR_DIGITS`).
String latinDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = ar.indexOf(ch);
    b.write(i < 0 ? ch : (i % 10).toString());
  }
  return b.toString();
}
