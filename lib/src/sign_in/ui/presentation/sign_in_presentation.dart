import 'package:loginflow_auth/src/core/access_code/access_code_format.dart';
import 'package:loginflow_auth/src/core/sso/sso_candidate.dart';
import 'package:loginflow_auth/src/sign_in/l10n/login_flow_strings.dart';
import 'package:loginflow_auth/src/sign_in/model/auth_method.dart';
import 'package:loginflow_auth/src/sign_in/model/field_error.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_copy.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_feedback.dart';
import 'package:loginflow_auth/src/sign_in/model/sign_in_phase.dart';
import 'package:loginflow_auth/src/sign_in/ui/sign_in_keys.dart';
import 'package:material_ui/material_ui.dart';

/// Label and icon of each method's button.
extension AuthMethodPresentation on AuthMethod {
  String toButtonLabel(LoginFlowStrings strings) => switch (this) {
    PasswordMethod() => strings.continueWithPassword,
    EmailOtpMethod() => strings.continueWithEmailCode,
    GoogleMethod() => strings.continueWithGoogle,
    MicrosoftMethod() => strings.continueWithMicrosoft,
    AppleMethod() => strings.continueWithApple,
    FacebookMethod() => strings.continueWithFacebook,
    PhoneApprovalMethod() => strings.continueWithPhoneApproval,
    QrSignInMethod() => strings.continueWithQrCode,
  };

  /// Stable key of the method's button, for tests and integration drivers.
  ValueKey<String> toButtonKey() =>
      ValueKey<String>('${SignInKeys.methodButtonPrefix}.$wireName');

  /// Federated providers carry no icon: their marks are trademarks the app
  /// adds per the providers' branding guidelines (Apple and Facebook render
  /// their own branded button widgets instead of this generic one — see
  /// `MethodPickerStep`).
  IconData? toIcon() => switch (this) {
    PasswordMethod() => Icons.password,
    EmailOtpMethod() => Icons.mail_outline,
    PhoneApprovalMethod() => Icons.phonelink_lock_outlined,
    QrSignInMethod() => Icons.qr_code_2,
    GoogleMethod() ||
    MicrosoftMethod() ||
    AppleMethod() ||
    FacebookMethod() => null,
  };
}

/// Text of the feedback banner; `null` hides it.
extension SignInFeedbackPresentation on SignInFeedback {
  String? toMessage(LoginFlowStrings strings) => switch (this) {
    SignInFeedback.none => null,
    SignInFeedback.invalidCredential => strings.feedbackInvalidCredential,
    SignInFeedback.codeExpired => strings.feedbackCodeExpired,
    SignInFeedback.network => strings.feedbackNetwork,
    SignInFeedback.sessionExpired => strings.feedbackSessionExpired,
    SignInFeedback.sessionRevoked => strings.feedbackSessionRevoked,
    SignInFeedback.ssoUnavailable => strings.feedbackSsoUnavailable,
    SignInFeedback.providerUnavailable => strings.feedbackProviderUnavailable,
    SignInFeedback.unexpected => strings.feedbackUnexpected,
    SignInFeedback.invalidAccessCode => strings.feedbackInvalidAccessCode,
    SignInFeedback.accessCodesUnavailable =>
      strings.feedbackAccessCodesUnavailable,
    SignInFeedback.accessCodeNotConfigured =>
      strings.feedbackAccessCodeNotConfigured,
    SignInFeedback.passwordRejected => strings.feedbackPasswordRejected,
    SignInFeedback.deviceSignInDenied => strings.feedbackDeviceSignInDenied,
    SignInFeedback.deviceSignInExpired => strings.feedbackDeviceSignInExpired,
  };
}

/// Field error texts; `null` means the field is fine.
extension FieldErrorPresentation on FieldError {
  String? toEmailMessage(LoginFlowStrings strings) => switch (this) {
    FieldError.none => null,
    FieldError.required => strings.emailRequired,
    FieldError.invalidEmail ||
    FieldError.incompleteAccessCode ||
    FieldError.passwordMismatch => strings.emailInvalid,
  };

  String? toPasswordMessage(LoginFlowStrings strings) => switch (this) {
    FieldError.none => null,
    FieldError.required ||
    FieldError.invalidEmail ||
    FieldError.incompleteAccessCode => strings.passwordRequired,
    FieldError.passwordMismatch => strings.passwordMismatch,
  };

  String? toCodeMessage(LoginFlowStrings strings) => switch (this) {
    FieldError.none => null,
    FieldError.required ||
    FieldError.invalidEmail ||
    FieldError.passwordMismatch => strings.codeRequired,
    FieldError.incompleteAccessCode => strings.accessCodeIncomplete(
      AccessCodeFormat.length,
    ),
  };
}

/// Branded title and subtitle, or the built-in texts.
extension SignInCopyPresentation on SignInCopy {
  String toTitle(LoginFlowStrings strings, String languageCode) =>
      title?.forLanguage(languageCode) ?? strings.signInTitle;

  String toSubtitle(LoginFlowStrings strings, String languageCode) =>
      subtitle?.forLanguage(languageCode) ?? strings.signInSubtitle;
}

/// How the Native SSO account is named in "Continue as …": its name, else
/// its email, else — a passkey-only account without a name — "Passkey
/// account", like LoginFlow's own account chooser; never its opaque `sub`.
extension SsoCandidatePresentation on SsoCandidate {
  String toDisplayName(LoginFlowStrings strings) =>
      name ?? email ?? strings.passkeyAccount;
}

/// Texts of the email-code step.
extension SignInOtpEntryPresentation on SignInOtpEntry {
  /// "Resend code", or "Resend code (0:42)" while its wait runs.
  String toResendLabel(LoginFlowStrings strings) => canResend
      ? strings.resendCode
      : strings.resendCodeCountdown(resendSecondsLeft.toClockText());
}

/// Texts of the phone-approval step.
extension SignInPhoneApprovalWaitingPresentation on SignInPhoneApprovalWaiting {
  /// "Expires in 1:42".
  String toExpiryLabel(LoginFlowStrings strings) =>
      strings.deviceSignInExpiresIn(secondsLeft.toClockText());
}

/// Texts of the QR step.
extension SignInQrWaitingPresentation on SignInQrWaiting {
  /// "Expires in 1:42".
  String toExpiryLabel(LoginFlowStrings strings) =>
      strings.deviceSignInExpiresIn(secondsLeft.toClockText());
}

/// A countdown in whole seconds as `m:ss`.
extension CountdownClockText on int {
  String toClockText() {
    final seconds = (this % 60).toString().padLeft(2, '0');
    return '${this ~/ 60}:$seconds';
  }
}
