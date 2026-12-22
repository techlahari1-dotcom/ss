import 'package:flutter_test/flutter_test.dart';
import 'package:sunrise_school/core/format.dart';

void main() {
  group('inr', () {
    test('uses Indian grouping', () {
      expect(inr(0), '₹0');
      expect(inr(800), '₹800');
      expect(inr(1200), '₹1,200');
      expect(inr(182000), '₹1,82,000');
      expect(inr(1234567), '₹12,34,567');
    });
    test('rounds and handles negatives', () {
      expect(inr(1199.6), '₹1,200');
      expect(inr(-1500), '-₹1,500');
    });
  });

  group('initials', () {
    test('first and last name', () => expect(initials('Aarav Kumar Sharma'), 'AS'));
    test('single name', () => expect(initials('priya'), 'P'));
    test('blank is a question mark', () => expect(initials('   '), '?'));
  });

  group('dates', () {
    test('niceDate', () {
      expect(niceDate('2026-12-22'), '22 Dec');
      expect(niceDate('2026-01-05'), '5 Jan');
      expect(niceDate('garbage'), 'garbage');
    });
    test('monthShort', () {
      expect(monthShort('2026-04'), 'Apr');
      expect(monthShort('x'), 'x');
    });
    test('isoDate pads', () => expect(isoDate(DateTime(2026, 3, 4)), '2026-03-04'));
    test('greeting by hour', () {
      expect(greeting(DateTime(2026, 1, 1, 9)), 'Good morning');
      expect(greeting(DateTime(2026, 1, 1, 14)), 'Good afternoon');
      expect(greeting(DateTime(2026, 1, 1, 20)), 'Good evening');
    });
  });

  group('roleAllowed', () {
    test('admin build allows only principal and office', () {
      expect(roleAllowed('PRINCIPAL', 'admin'), isTrue);
      expect(roleAllowed('OFFICE', 'admin'), isTrue);
      expect(roleAllowed('TEACHER', 'admin'), isFalse);
      expect(roleAllowed('PARENT', 'admin'), isFalse);
    });
    test('mobile build allows only teacher and parent', () {
      expect(roleAllowed('TEACHER', 'mobile'), isTrue);
      expect(roleAllowed('PARENT', 'mobile'), isTrue);
      expect(roleAllowed('PRINCIPAL', 'mobile'), isFalse);
    });
    test('all build allows everyone', () => expect(roleAllowed('OFFICE', 'all'), isTrue));
  });
}
