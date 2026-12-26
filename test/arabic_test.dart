import 'package:app/core/arabic.dart';
import 'package:flutter_test/flutter_test.dart';

/// القيم المتوقَّعة مأخوذة من تشغيل دوال `app.py` v5.2.0 نفسها على المدخلات ذاتها،
/// لا من قراءة الكود. أي اختلاف هنا يعني أن البحث في Flutter سيعطي نتيجة مختلفة
/// عن الإصدار الحالي — وهو ما يجب ألّا يحدث.
void main() {
  group('fold', () {
    test('يحذف التشكيل', () {
      expect(fold('مُحَمَّد'), 'محمد');
      expect(fold('عَبْدُ اللَّه'), 'عبد الله');
    });
    test('يوحّد الألف والياء والتاء المربوطة', () {
      expect(fold('أحمد'), 'احمد');
      expect(fold('إبراهيم'), 'ابراهيم');
      expect(fold('آل خطيب'), 'ال خطيب');
      expect(fold('مصطفى'), 'مصطفي');
      expect(fold('فاطمة'), 'فاطمه');
    });
    test('الفارغ يبقى فارغاً', () {
      expect(fold(''), '');
      expect(fold(null), '');
    });
  });

  group('skey', () {
    test('الصيغ المختلفة تعطي مفتاحاً واحداً', () {
      expect(skey('عبد الله'), 'عبدالله');
      expect(skey('عبدالله'), 'عبدالله');
      expect(skey('عَبْدُ اللَّه'), 'عبدالله');
      expect(skey('أبو بكر'), 'ابوبكر');
      expect(skey('ابوبكر'), 'ابوبكر');
      expect(skey('سيف الدين'), 'سيفالدين');
      expect(skey('سيفالدين'), 'سيفالدين');
    });
    test('كراسي الهمزة', () {
      expect(skey('رئيس'), 'رييس');
      expect(skey('مؤمن'), 'مومن');
      expect(skey('أسماء'), 'اسما');
    });
  });

  group('spaceVariants', () {
    test('المفصول يعطي المدموج', () {
      expect(spaceVariants(fold('عبد الله')), ['عبد الله', 'عبدالله']);
      expect(spaceVariants(fold('فتح الله')), ['فتح الله', 'فتحالله']);
      expect(spaceVariants(fold('ذو النون')), ['ذو النون', 'ذوالنون']);
    });
    test('المدموج يعطي المفصول', () {
      expect(spaceVariants(fold('عبدالله')), ['عبدالله', 'عبد الله']);
      expect(spaceVariants(fold('ابوبكر')), ['ابوبكر', 'ابو بكر']);
      expect(spaceVariants(fold('سيفالدين')), ['سيفالدين', 'سيف الدين']);
    });
    test('الاسم المفرد يبقى صيغة واحدة', () {
      expect(spaceVariants(fold('محمد')), ['محمد']);
      expect(spaceVariants(fold('آل خطيب')), ['ال خطيب']);
    });
    test('الحد الأقصى أربع صيغ', () {
      expect(spaceVariants(fold('عبد الله ابو بكر')).length, lessThanOrEqualTo(4));
    });
    test('الفارغ يعطي قائمة فارغة', () {
      expect(spaceVariants(''), isEmpty);
      expect(spaceVariants(null), isEmpty);
    });
  });

  group('familyKey', () {
    test('آل س و ال س و س عائلة واحدة', () {
      expect(familyKey('آل خطيب'), 'خطيب');
      expect(familyKey('ال خطيب'), 'خطيب');
      expect(familyKey('خطيب'), 'خطيب');
    });
    test('لا يُقطع البادئة إن بقي أقل من ثلاثة أحرف', () {
      expect(familyKey('الفي'), 'الفي');
    });
  });

  group('isBlankField', () {
    test('القيم الفارغة في المصدر', () {
      expect(isBlankField(''), isTrue);
      expect(isBlankField('-'), isTrue);
      expect(isBlankField('0'), isTrue);
      expect(isBlankField(null), isTrue);
      expect(isBlankField('غزة'), isFalse);
    });
  });

  group('latinDigits', () {
    test('الأرقام العربية والفارسية', () {
      expect(latinDigits('٩٠٠٠٠٠٠٠١'), '900000001');
      expect(latinDigits('۱۲۳'), '123');
      expect(latinDigits('محمد ١٢'), 'محمد 12');
    });
  });
}
