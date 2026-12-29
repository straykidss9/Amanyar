import 'package:flutter_test/flutter_test.dart';
import 'package:madarino_ai/main.dart';

void main() {
  group('AmanYar expanded message checks', () {
    final phishingSamples = <String>[
      'حساب شما مسدود می شود؛ رمز پویا را وارد کنید https://secure-login.example.com/verify',
      'شما برنده جایزه شدید؛ برای دریافت هدیه شماره کارت را ثبت کنید.',
      'برای مشاهده ابلاغیه قضایی فوری وارد لینک شوید https://notice.example.org',
      'هزینه ارسال بسته را همین حالا پرداخت کنید تا مرسوله برگشت نخورد.',
      'کد یکبار مصرف را برای پشتیبانی ارسال کنید.',
      'اطلاعات بانکی را برای فعال سازی حساب وارد کنید.',
      'یارانه شما قطع می شود؛ برای ثبت اطلاعات هویتی کلیک کنید.',
      'تراکنش ناموفق؛ برای لغو فوری تراکنش روی لینک زیر کلیک کنید https://pay-check.example.net',
      'شماره کارت و cvv2 را ارسال کنید.',
      'برای رفع مسدودی رمز عبور را وارد کنید.',
      'پرداخت جریمه فوری از طریق لینک زیر انجام دهید https://fine.example.com',
      'در واتساپ پیام دهید و شماره کارت را برای دریافت جایزه ارسال کنید.',
    ];

    final benignSamples = <String>[
      'سلام، جلسه کلاس فردا ساعت ده در سالن برگزار می‌شود.',
      'لطفاً فایل تمرین را تا پایان هفته ارسال کنید.',
      'جلسه مشاوره روز دوشنبه ساعت پانزده برگزار می‌شود.',
      'گزارش ماهانه آماده شد و در پوشه مشترک قرار گرفت.',
      'کتاب را فردا به کتابخانه برمی‌گردانم.',
      'سفارش شما ثبت شد و پس از آماده‌سازی اطلاع‌رسانی می‌شود.',
      'برنامه هفتگی نیمسال در سامانه آموزشی منتشر شد.',
      'یادآوری قرار ملاقات برای روز دوشنبه ثبت شد.',
      'نتیجه آزمون در پنل دانشجویی منتشر خواهد شد.',
      'فردا کلاس به دلیل تعطیلی برگزار نخواهد شد.',
      'لطفاً نسخه نهایی فایل را در سامانه درس بارگذاری کنید.',
      'با تشکر از حضور شما، نظرسنجی کلاس در گروه قرار گرفت.',
    ];

    test('labeled sample set: report confusion matrix and metrics', () {
      var truePositive = 0;
      var falsePositive = 0;
      var trueNegative = 0;
      var falseNegative = 0;

      for (final sample in phishingSamples) {
        final predictedPhishing = analyzeMessage(sample).score >= 20;
        if (predictedPhishing) {
          truePositive++;
        } else {
          falseNegative++;
        }
      }

      for (final sample in benignSamples) {
        final predictedPhishing = analyzeMessage(sample).score >= 20;
        if (predictedPhishing) {
          falsePositive++;
        } else {
          trueNegative++;
        }
      }

      final total = phishingSamples.length + benignSamples.length;
      final accuracy = (truePositive + trueNegative) / total;
      final precision = truePositive + falsePositive == 0
          ? 0.0
          : truePositive / (truePositive + falsePositive);
      final recall = truePositive + falseNegative == 0
          ? 0.0
          : truePositive / (truePositive + falseNegative);
      final f1 = precision + recall == 0
          ? 0.0
          : 2 * precision * recall / (precision + recall);

      // This is a small internal regression set, not an independent benchmark.
      // Keep the output visible in `flutter test -r expanded` for review.
      // ignore: avoid_print
      print(
        'AmanYar internal set: n=$total, TP=$truePositive, '
        'FP=$falsePositive, TN=$trueNegative, FN=$falseNegative, '
        'Accuracy=${accuracy.toStringAsFixed(3)}, '
        'Precision=${precision.toStringAsFixed(3)}, '
        'Recall=${recall.toStringAsFixed(3)}, '
        'F1=${f1.toStringAsFixed(3)}',
      );

      expect(total, 24);
      expect(truePositive, greaterThanOrEqualTo(10));
      expect(trueNegative, greaterThanOrEqualTo(10));
    });
  });

  group('AmanYar expanded link checks', () {
    test('downloadable executable receives an additional warning', () {
      final result = analyzeLink('https://files.example.org/update.apk');
      expect(result.score, greaterThanOrEqualTo(14));
      expect(result.reasons.any((r) => r.contains('فایل اجرایی')), isTrue);
    });

    test('redirect parameter is disclosed', () {
      final result = analyzeLink(
        'https://example.org/continue?redirect=https://other.example',
      );
      expect(result.reasons.any((r) => r.contains('هدایت')), isTrue);
    });

    test('ordinary HTTPS domain remains low risk', () {
      final result = analyzeLink('https://google.com');
      expect(result.score, lessThan(20));
      expect(result.level, 'کم‌خطر');
    });

    test('invalid input is not called malicious', () {
      final result = analyzeLink('https://');
      expect(result.level, 'نامعتبر');
      expect(result.score, 0);
    });
  });
}
