import 'package:flutter_test/flutter_test.dart';
import 'package:work_hours_tracker/core/monetization/ads.dart';

void main() {
  test(
    'interstitial requires completed work, a cooldown and a session cap',
    () {
      final frequency = InterstitialFrequency();
      frequency.completedActions = 2;
      expect(frequency.allowed(Duration.zero), isFalse);
      frequency.completedActions = 3;
      expect(frequency.allowed(Duration.zero), isTrue);
      frequency.shown(Duration.zero);
      expect(frequency.allowed(const Duration(seconds: 179)), isFalse);
      expect(frequency.allowed(const Duration(seconds: 180)), isTrue);
      frequency.shown(const Duration(seconds: 180));
      frequency.shown(const Duration(seconds: 360));
      expect(frequency.allowed(const Duration(seconds: 600)), isFalse);
    },
  );
}
