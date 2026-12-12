import 'package:flutter_test/flutter_test.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_phase.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_state.dart';
import 'package:material_ui/material_ui.dart';

import 'golden_test_harness.dart';
import 'golden_variants.dart';

/// `SignInMessageStep` for `SignInLockedOut`: the 429 countdown screen.
void main() {
  const screen = 'lockout';
  const state = SignInState(phase: SignInLockedOut(secondsLeft: 27));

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
