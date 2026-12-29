import 'package:flutter_test/flutter_test.dart';
import 'package:madarino_ai/main.dart';

void main() {
  group('AmanYar message analysis', () {
    test('empty message asks for input and does not claim danger', () {
      final result = analyzeMessage('   ');
      expect(result.score, 0);
      expect(result.advice, contains('وارد'));
    });

    test('ordinary informational message is not classified as high risk', () {
      final result = analyzeMessage(
        'سلام، جلسه کلاس فردا ساعت ده در سالن برگزار می شود.',
      );
      expect(result.score, lessThan(60));
    });

    test('credential submission with urgency is high risk', () {
      final result = analyzeMessage(
        'حساب شما فوری مسدود می شود؛ رمز پویا را در لینک زیر وارد کنید.',
      );
      expect(result.score, greaterThanOrEqualTo(60));
      expect(result.level, 'مشکوک');
      expect(result.reasons, isNotEmpty);
    });

    test('embedded suspicious URL is considered in message analysis', () {
      final result = analyzeMessage(
        'برای تأیید حساب وارد شوید https://secure-login.example.com/verify',
      );
      expect(result.reasons.any((reason) => reason.contains('لینک داخل پیام')), isTrue);
      expect(result.score, greaterThan(0));
    });
  });

  group('AmanYar link analysis', () {
    test('ordinary HTTPS URL has no strong local warning indicators', () {
      final result = analyzeLink('https://google.com');
      expect(result.level, 'کم‌خطر');
      expect(result.score, lessThan(20));
    });

    test('HTTP and credential-themed URL is flagged for review', () {
      final result = analyzeLink('http://secure-login.example.com/verify');
      expect(result.score, greaterThanOrEqualTo(20));
      expect(result.reasons, isNotEmpty);
    });

    test('malformed URL is marked invalid rather than malicious', () {
      final result = analyzeLink('https://');
      expect(result.level, 'نامعتبر');
      expect(result.score, 0);
    });

    test('numbered URL pasted from a message is normalized', () {
      final result = analyzeLink('۱. https://google.com');
      expect(result.level, 'کم‌خطر');
    });
  });
}
