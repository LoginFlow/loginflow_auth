import 'package:flutter_test/flutter_test.dart';
import 'package:loginflow_auth/src/core/sso/sso_candidate.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_phase.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_state.dart';
import 'package:material_ui/material_ui.dart';

import 'golden_test_harness.dart';
import 'golden_variants.dart';

/// `SsoConfirmStep`: "Continue as …" for a sibling app's Native SSO
/// session (`doc/decisions.md` D13).
void main() {
  const screen = 'sso_confirm';
  const state = SignInState(
    phase: SignInSsoConfirm(
      candidate: SsoCandidate(
        subject: 'cu_ana',
        name: 'Ana Ruiz',
        email: 'ana@example.com',
      ),
    ),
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
