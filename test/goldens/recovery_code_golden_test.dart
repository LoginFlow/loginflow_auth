import 'package:flutter_test/flutter_test.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_phase.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_state.dart';
import 'package:material_ui/material_ui.dart';

import 'golden_test_harness.dart';
import 'golden_variants.dart';

/// `TotpStep` with `isRecoveryCode: true`: same widget as `totp`, a
/// distinct screen by instructions and field shape — kept as its own
/// golden group (one golden per widget *variant*, not one giant combined
/// screen).
void main() {
  const screen = 'recovery_code';
  const state = SignInState(
    phase: SignInTotpEntry(isRecoveryCode: true, canUseRecoveryCode: true),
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
