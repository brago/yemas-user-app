import 'package:booking_system_flutter/main.dart';
import 'package:booking_system_flutter/network/rest_apis.dart';
import 'package:booking_system_flutter/utils/colors.dart';
import 'package:booking_system_flutter/utils/constant.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:nb_utils/nb_utils.dart';

/// Google and Apple sign-in, shared by the sign-in and sign-up screens.
/// The server creates the account on the first sign-in, so the same buttons
/// both log in and sign up.

/// Signs in with Google and saves the session. Returns false if it failed or was cancelled.
Future<bool> signInWithGoogleAndSave(BuildContext context) async {
  if (appStore.isLoading) return false;
  appStore.setLoading(true);
  try {
    final googleUser = await authService.signInWithGoogle(context);
    String firstName = '';
    String lastName = '';
    if (googleUser.displayName.validate().split(' ').length >= 1) firstName = googleUser.displayName.splitBefore(' ');
    if (googleUser.displayName.validate().split(' ').length >= 2) lastName = googleUser.displayName.splitAfter(' ');

    final Map<String, dynamic> request = {
      'first_name': firstName,
      'last_name': lastName,
      'email': googleUser.email,
      'username': googleUser.email.splitBefore('@').replaceAll('.', '').toLowerCase(),
      'social_image': googleUser.photoURL,
      'login_type': LOGIN_TYPE_GOOGLE,
      'firebase_token': await googleUser.getIdToken(),
    };
    final loginResponse = await loginUser(request, isSocialLogin: true);
    loginResponse.userData!.profileImage = googleUser.photoURL.validate();

    await saveUserData(loginResponse.userData!);
    appStore.setLoginType(LOGIN_TYPE_GOOGLE);
    authService.verifyFirebaseUser();
    return true;
  } catch (e) {
    log(e.toString());
    toast(e.toString());
    return false;
  } finally {
    appStore.setLoading(false);
  }
}

/// Signs in with Apple (iPhone only) and saves the session. Returns false if it failed or was cancelled.
Future<bool> signInWithAppleAndSave() async {
  if (appStore.isLoading) return false;
  appStore.setLoading(true);
  try {
    final req = await authService.appleSignIn();
    final String email = req['email'] ?? 'unknown_${DateTime.now().millisecondsSinceEpoch}@apple.com';
    String firstName = req['first_name']?.toString().trim() ?? '';
    String lastName = req['last_name']?.toString().trim() ?? '';

    // Apple gives the name only on the first sign-in.
    if (firstName.isEmpty || lastName.isEmpty) {
      final parts = email.split('@').first.split('.');
      firstName = parts.first.capitalizeFirstLetter();
      lastName = parts.length > 1 ? parts[1].capitalizeFirstLetter() : 'User';
    }

    req['first_name'] = firstName;
    req['last_name'] = lastName;
    req['firebase_token'] = await FirebaseAuth.instance.currentUser?.getIdToken();

    final value = await loginUser(req, isSocialLogin: true);
    await saveUserData(value.userData!);
    appStore.setLoginType(LOGIN_TYPE_APPLE);
    authService.verifyFirebaseUser();
    return true;
  } catch (e) {
    log(e.toString());
    toast(e.toString());
    return false;
  } finally {
    appStore.setLoading(false);
  }
}

/// "Ou continuer avec" + the Google button (and Apple on iPhone), when the admin turned them on.
class SocialSignInButtons extends StatelessWidget {
  final VoidCallback onGoogle;
  final VoidCallback onApple;

  const SocialSignInButtons({super.key, required this.onGoogle, required this.onApple});

  @override
  Widget build(BuildContext context) {
    final bool google = appConfigurationStore.googleLoginStatus;
    final bool apple = isIOS && appConfigurationStore.appleLoginStatus;
    if (!appConfigurationStore.socialLoginStatus || getBoolAsync(HAS_IN_REVIEW) || (!google && !apple)) {
      return const Offstage();
    }

    return Column(
      children: [
        20.height,
        Row(
          children: [
            Divider(color: context.dividerColor, thickness: 2).expand(),
            16.width,
            Text(language.lblOrContinueWith, style: secondaryTextStyle()),
            16.width,
            Divider(color: context.dividerColor, thickness: 2).expand(),
          ],
        ),
        24.height,
        if (google) _button(context, icon: const GoogleLogoWidget(size: 16), iconPadding: 12, text: language.lblSignInWithGoogle, onTap: onGoogle),
        if (google && apple) 16.height,
        if (apple) _button(context, icon: const Icon(Icons.apple), iconPadding: 8, text: language.lblSignInWithApple, onTap: onApple),
      ],
    );
  }

  Widget _button(BuildContext context, {required Widget icon, required double iconPadding, required String text, required VoidCallback onTap}) {
    return AppButton(
      text: '',
      color: context.cardColor,
      padding: const EdgeInsets.all(8),
      textStyle: boldTextStyle(),
      width: context.width() - context.navigationBarHeight,
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(iconPadding),
            decoration: boxDecorationWithRoundedCorners(backgroundColor: primaryColor.withValues(alpha: 0.1), boxShape: BoxShape.circle),
            child: icon,
          ),
          Text(text, style: boldTextStyle(size: 12), textAlign: TextAlign.center).expand(),
        ],
      ),
      onTap: onTap,
    );
  }
}
