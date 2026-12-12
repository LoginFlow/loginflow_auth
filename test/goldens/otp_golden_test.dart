import 'package:flutter_test/flutter_test.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_phase.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_state.dart';
import 'package:material_ui/material_ui.dart';

import 'golden_test_harness.dart';
import 'golden_variants.dart';

/// `OtpStep`: the one-time email code form after the code was sent.
void main() {
  const screen = 'otp_code';
  const state = SignInState(
    phase: SignInOtpEntry(email: 'ana@example.com', resendSecondsLeft: 0),
  );

  for (final variant in baseGoldenVariants) {
    testWidgets('$screen renders — ${variant.name}', (tester) async {
      await pumpSignInGolden(
        tester,
        state: state,
        size: variant.size,
        brightness: variant.brightness,
      );

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile(goldenPath(screen, variant.name)),
      );
    });
  }
}
