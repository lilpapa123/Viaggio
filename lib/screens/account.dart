import 'package:favorite_places/screens/palces.dart';
import 'package:favorite_places/widgets/places_grid.dart';
import 'package:favorite_places/l10n/l10n.dart';
import 'package:favorite_places/providers/auth_provider.dart';

import 'package:favorite_places/providers/social_provider.dart';
import 'package:favorite_places/providers/user_palces.dart';
import 'package:favorite_places/widgets/badge_widgets.dart';
import 'package:favorite_places/widgets/social_widgets.dart';
import 'package:favorite_places/screens/edit_profile.dart';
import 'package:favorite_places/screens/world_map.dart';
import 'package:favorite_places/screens/phone_verify.dart';
import 'package:favorite_places/screens/settings.dart';
import 'package:favorite_places/services/profile_photo.dart';
import 'package:favorite_places/widgets/profile_photo_picker.dart';
import 'package:favorite_places/theme/app_theme.dart';
import 'package:favorite_places/widgets/app_icon.dart';
import 'package:favorite_places/widgets/app_text_field.dart';
import 'package:favorite_places/widgets/golden_hour.dart';
import 'package:favorite_places/widgets/page_header.dart';
import 'package:favorite_places/widgets/pill_button.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Account tab: a sign-in form when signed out, the profile when signed in.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final profile = ref.watch(myProfileProvider);
    final user = authState.value;

    // A username is required. Only ask once it's known to be missing: while
    // loading or after an error the account stays usable.
    if (user != null &&
        profile.hasValue &&
        (profile.value?.username ?? '').isEmpty) {
      return EditProfileScreen(
        // Keeps what is typed when the account refreshes mid-save.
        key: ValueKey(user.uid),
        user: user,
        shownName: _shownName(
          context,
          user,
          user.displayName?.trim() ?? '',
          '',
        ),
        setup: true,
      );
    }

    return Scaffold(
      body: GoldenHour(
        child: SafeArea(
          bottom: false,
          child: authState.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: AppColors.accent),
            ),
            error: (error, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.page),
                child: Text(
                  context.l10n.signInUnavailable('$error'),
                  textAlign: TextAlign.center,
                  style: AppText.meta(),
                ),
              ),
            ),
            data: (user) =>
                user == null ? const _SignInForm() : _Profile(user: user),
          ),
        ),
      ),
    );
  }
}

/// The name, else the username, else the start of the email: for the avatar's
/// letter. The name line on Account only ever shows a real name.
String _shownName(
  BuildContext context,
  User user,
  String name,
  String username,
) {
  if (name.isNotEmpty) {
    return name;
  }
  if (username.isNotEmpty) {
    return username;
  }
  final email = user.email ?? '';
  final local = email.split('@').first;
  return local.isEmpty
      ? context.l10n.you
      : local[0].toUpperCase() + local.substring(1);
}

class _SignInForm extends ConsumerStatefulWidget {
  const _SignInForm();

  @override
  ConsumerState<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends ConsumerState<_SignInForm> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isSignUp = false;
  bool _isBusy = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      _showMessage(context.l10n.enterEmailPassword);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isBusy = true);
    final auth = ref.read(firebaseAuthProvider);
    try {
      if (_isSignUp) {
        await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await auth.signInWithEmailAndPassword(email: email, password: password);
      }
      // authStateProvider swaps this form for the profile automatically.
    } on FirebaseAuthException catch (error) {
      _showMessage(_messageFor(error));
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _resetPassword() async {
    final l10n = context.l10n;
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _showMessage(l10n.typeEmailFirst);
      return;
    }
    try {
      await ref.read(firebaseAuthProvider).sendPasswordResetEmail(email: email);
      _showMessage(l10n.resetLinkSent(email));
    } on FirebaseAuthException catch (error) {
      _showMessage(_messageFor(error));
    }
  }

  String _messageFor(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return context.l10n.errInvalidEmail;
      case 'user-disabled':
        return context.l10n.errUserDisabled;
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return context.l10n.errWrongCredentials;
      case 'email-already-in-use':
        return context.l10n.errEmailInUse;
      case 'weak-password':
        return context.l10n.errWeakPassword;
      case 'too-many-requests':
        return context.l10n.errTooManyAttempts;
      case 'network-request-failed':
        return context.l10n.noConnection;
      case 'operation-not-allowed':
        return context.l10n.errEmailNotEnabled;
      default:
        return error.message ?? context.l10n.errSignInFailed(error.code);
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(bottom: bottomBarClearance(context)),
      children: [
        PageHeader(
          title: _isSignUp
              ? context.l10n.createAccount
              : context.l10n.welcomeBack,
          subtitle: _isSignUp
              ? context.l10n.signUpSubtitle
              : context.l10n.signInSubtitle,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            AppSpace.sm,
            AppSpace.page,
            0,
          ),
          child: AutofillGroup(
            // The form on a frosted card over the golden wash.
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: GoldenHour.card(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    label: context.l10n.email,
                    controller: _emailController,
                    hintText: 'you@example.com',
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                  ),
                  const SizedBox(height: AppSpace.lg),
                  AppTextField(
                    label: context.l10n.password,
                    controller: _passwordController,
                    hintText: _isSignUp ? context.l10n.atLeast6Chars : '••••••',
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    autofillHints: [
                      _isSignUp
                          ? AutofillHints.newPassword
                          : AutofillHints.password,
                    ],
                  ),
                  if (!_isSignUp)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: _isBusy ? null : _resetPassword,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.accent,
                        ),
                        child: Text(
                          context.l10n.forgotPassword,
                          style: AppText.label(color: AppColors.accent),
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: AppSpace.lg),
                  PillButton(
                    label: _isBusy
                        ? context.l10n.pleaseWait
                        : (_isSignUp
                              ? context.l10n.createAccount
                              : context.l10n.signIn),
                    icon: Icons.arrow_forward_rounded,
                    large: true,
                    expanded: true,
                    glow: true,
                    onPressed: _isBusy ? null : _submit,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _isSignUp
                  ? context.l10n.alreadyHaveAccount
                  : context.l10n.newHere,
              style: AppText.meta(),
            ),
            TextButton(
              onPressed: _isBusy
                  ? null
                  : () => setState(() => _isSignUp = !_isSignUp),
              style: TextButton.styleFrom(foregroundColor: AppColors.accent),
              child: Text(
                _isSignUp ? context.l10n.signIn : context.l10n.createAnAccount,
                style: AppText.label(color: AppColors.accent),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
          child: Text(
            context.l10n.placesStayOnPhone,
            textAlign: TextAlign.center,
            style: AppText.meta(color: AppColors.faint),
          ),
        ),
      ],
    );
  }
}

class _Profile extends ConsumerWidget {
  const _Profile({required this.user});

  final User user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(userPlacesProvider);
    final profile = ref.watch(myProfileProvider).value;
    final bio = profile?.bio ?? '';
    final username = profile?.username ?? '';
    // From the profile, as everyone else sees it. The copy on the sign-in
    // account can still hold a name that was removed.
    final name = profile?.displayName ?? '';
    final shownName = _shownName(context, user, name, username);
    final photo = profile?.photoUrl ?? user.photoURL;
    final localPhoto = ref.watch(profilePhotoProvider(user.uid)).value;
    return ListView(
      padding: EdgeInsets.only(bottom: bottomBarClearance(context)),
      children: [
        PageHeader(
          title: username.isEmpty ? context.l10n.tabAccount : username,
          titleIsUsername: username.isNotEmpty,
          subtitle: context.l10n.accountSubtitle,
          trailing: CircleIconButton(
            icon: Icon(Icons.menu_rounded, color: AppColors.ink),
            semanticLabel: context.l10n.menu,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (ctx) =>
                    _AccountMenu(user: user, shownName: shownName),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Profile card, frosted over the golden wash.
              Container(
                padding: const EdgeInsets.all(AppSpace.lg),
                decoration: GoldenHour.card(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Instagram-style: photo with the counters beside it, then
                    // name, email and badge underneath.
                    Row(
                      children: [
                        Semantics(
                          button: true,
                          label: context.l10n.changeProfilePhoto,
                          excludeSemantics: true,
                          child: GestureDetector(
                            onTap: () => changeProfilePhoto(
                              context,
                              uid: user.uid,
                              hasPhoto: localPhoto != null || photo != null,
                            ),
                            child: Container(
                              width: 72,
                              height: 72,
                              // A cream ring inside a light-green one.
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF2A7C13)
                                        .withValues(alpha: .3),
                                    blurRadius: 24,
                                    offset: const Offset(0, 12),
                                  ),
                                  const BoxShadow(
                                    color: Color(0xFF76C457),
                                    spreadRadius: 5,
                                  ),
                                  BoxShadow(
                                    color: AppColors.surface,
                                    spreadRadius: 3,
                                  ),
                                ],
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  ClipOval(
                                    child: SizedBox(
                                      width: 72,
                                      height: 72,
                                      // The shared photo is the same on
                                      // every phone; this phone's file is
                                      // only for when there is none yet.
                                      child: photo != null
                                          ? Image(
                                              image: sharedPhoto(photo),
                                              fit: BoxFit.cover,
                                            )
                                          : localPhoto != null
                                          ? Image.file(
                                              localPhoto,
                                              fit: BoxFit.cover,
                                              cacheWidth: 216,
                                            )
                                          : Container(
                                              decoration: const BoxDecoration(
                                                gradient: LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [
                                                    Color(0xFF2A7C13),
                                                    Color(0xFF76C457),
                                                  ],
                                                ),
                                              ),
                                              alignment: Alignment.center,
                                              child: Text(
                                                shownName[0].toUpperCase(),
                                                style: AppText.heading(
                                                  color: Colors.white,
                                                ).copyWith(fontSize: 28),
                                              ),
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: ProfileStats(
                            uid: user.uid,
                            places: places.length,
                            card: false,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.md),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (name.isNotEmpty) ...[
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.title().copyWith(height: 1.4),
                                ),
                                const SizedBox(height: 4),
                              ],
                              Text(
                                user.email ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.meta().copyWith(height: 1.4),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpace.sm),
                        WorldMapButton(uid: user.uid),
                      ],
                    ),
                    if (bio.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.xs),
                      Text(bio, style: AppText.note()),
                    ],
                    const SizedBox(height: AppSpace.md),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: EarnedBadgesRow(places: places),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.xxl),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.yourPlaces,
                      style: AppText.overline(),
                    ),
                  ),
                  if (places.isNotEmpty)
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (ctx) => const PalcesScreen(),
                        ),
                      ),
                      child: Text(
                        context.l10n.seeAll,
                        style: AppText.label(color: AppColors.accent),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 9),
              if (places.isEmpty)
                Text(context.l10n.noPlacesYetHint, style: AppText.meta())
              else
                PlacesGrid(places: places),
            ],
          ),
        ),
      ],
    );
  }
}

/// The Account menu (top-left button): account settings, profile,
/// settings, privacy, backup, and help.
class _AccountMenu extends ConsumerWidget {
  const _AccountMenu({required this.user, required this.shownName});

  final User user;
  final String shownName;

  void _editProfile(BuildContext context, String shownName) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => EditProfileScreen(user: user, shownName: shownName),
      ),
    );
  }

  void _info(BuildContext context, String title, String body) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.page,
            0,
            AppSpace.page,
            AppSpace.xxl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.title()),
              const SizedBox(height: AppSpace.sm),
              Text(body, style: AppText.note(color: AppColors.muted)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: GoldenHour(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.only(bottom: bottomBarClearance(context)),
            children: [
              PageHeader(
                leading: CircleIconButton(
                  icon: AppIcon('back', color: AppColors.ink),
                  semanticLabel: context.l10n.back,
                  background: AppColors.surface.withValues(alpha: .82),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                title: context.l10n.menu,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(context.l10n.yourSpace, style: AppText.overline()),
                    const SizedBox(height: 9),
                    Container(
                      decoration: GoldenHour.card(),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          _SettingRow(
                            iconWidget: Icon(
                              Icons.manage_accounts_outlined,
                              size: 18,
                              color: AppColors.accent,
                            ),
                            iconBackground: AppColors.background,
                            title: context.l10n.accountSettings,
                            subtitle: context.l10n.accountSettingsSubtitle,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (ctx) =>
                                    _AccountSettingsScreen(user: user),
                              ),
                            ),
                          ),
                          const _RowDivider(),
                          _SettingRow(
                            icon: 'person_small',
                            iconBackground: AppColors.background,
                            title: context.l10n.profilePreferences,
                            subtitle: context.l10n.makeYourselfAtHome,
                            onTap: () => _editProfile(context, shownName),
                          ),
                          const _RowDivider(),
                          _SettingRow(
                            iconWidget: Icon(
                              Icons.tune,
                              size: 18,
                              color: AppColors.accent,
                            ),
                            iconBackground: AppColors.background,
                            title: context.l10n.settingsTitle,
                            subtitle: context.l10n.settingsRowSubtitle,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (ctx) => const SettingsScreen(),
                              ),
                            ),
                          ),
                          const _RowDivider(),
                          _SettingRow(
                            icon: 'lock',
                            iconBackground: AppColors.accentSoft,
                            title: context.l10n.privateByDefault,
                            subtitle: context.l10n.placesJustForYou,
                            onTap: () => _info(
                              context,
                              context.l10n.privateByDefault,
                              context.l10n.privateBody,
                            ),
                          ),
                          const _RowDivider(),
                          _SettingRow(
                            icon: 'cloud',
                            iconBackground: AppColors.background,
                            title: context.l10n.backupSync,
                            subtitle: context.l10n.memoriesKeptSafe,
                            onTap: () => _info(
                              context,
                              context.l10n.backupSync,
                              context.l10n.backupBody,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _HelpCard(
                      label: context.l10n.aLittleHelpQ,
                      onTap: () => _info(
                        context,
                        context.l10n.aLittleHelp,
                        context.l10n.helpBody,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Account settings, from the menu: phone and email verification, changing
/// the email or password, the people you blocked, and deleting the account.
class _AccountSettingsScreen extends ConsumerStatefulWidget {
  const _AccountSettingsScreen({required this.user});

  final User user;

  @override
  ConsumerState<_AccountSettingsScreen> createState() =>
      _AccountSettingsScreenState();
}

class _AccountSettingsScreenState
    extends ConsumerState<_AccountSettingsScreen> {
  User get _user => ref.read(authStateProvider).value ?? widget.user;

  /// Email and password changes only apply to email sign-in accounts.
  bool get _usesPassword =>
      _user.email != null &&
      _user.providerData.any((p) => p.providerId == 'password');

  void _verifyPhone(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (ctx) => const PhoneVerifyScreen()),
    );
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  String _authError(FirebaseAuthException error) {
    final l10n = context.l10n;
    return switch (error.code) {
      'wrong-password' ||
      'invalid-credential' ||
      'missing-password' => l10n.errWrongCredentials,
      'invalid-email' || 'missing-email' => l10n.errInvalidEmail,
      'email-already-in-use' => l10n.errEmailInUse,
      'weak-password' => l10n.errWeakPassword,
      'too-many-requests' => l10n.errTooManyAttempts,
      'network-request-failed' => l10n.noConnection,
      'requires-recent-login' => l10n.errRecentLogin,
      _ => l10n.somethingWentWrong,
    };
  }

  /// Sends a link that verifies the account's email.
  Future<void> _verifyEmail() async {
    final l10n = context.l10n;
    final user = _user;
    try {
      // Picks up a link opened in the mail app since signing in.
      await user.reload();
    } on FirebaseAuthException catch (_) {}
    if ((ref.read(firebaseAuthProvider).currentUser ?? user).emailVerified) {
      _say(l10n.emailVerified);
      return;
    }
    try {
      await user.sendEmailVerification();
      _say(l10n.verificationSent(user.email ?? ''));
    } on FirebaseAuthException catch (error) {
      _say(_authError(error));
    }
  }

  /// Asks for [fields] in a dialog; null when cancelled.
  Future<List<String>?> _ask(
    String title,
    List<(String hint, bool secret, TextInputType type)> fields,
  ) => showDialog<List<String>>(
    context: context,
    builder: (ctx) => _FieldsDialog(title: title, fields: fields),
  );

  /// Firebase wants a fresh sign-in before changing the email or password.
  Future<void> _reauthenticate(String password) =>
      _user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: _user.email!, password: password),
      );

  Future<void> _changeEmail() async {
    final l10n = context.l10n;
    final values = await _ask(l10n.changeEmail, [
      (l10n.newEmailHint, false, TextInputType.emailAddress),
      (l10n.currentPasswordHint, true, TextInputType.visiblePassword),
    ]);
    if (values == null) {
      return;
    }
    final [email, password] = values;
    try {
      await _reauthenticate(password);
      // The email changes once the link sent to the new address is opened.
      await _user.verifyBeforeUpdateEmail(email);
      _say(l10n.emailChangeSent(email));
    } on FirebaseAuthException catch (error) {
      _say(_authError(error));
    }
  }

  Future<void> _changePassword() async {
    final l10n = context.l10n;
    final values = await _ask(l10n.changePassword, [
      (l10n.currentPasswordHint, true, TextInputType.visiblePassword),
      (l10n.newPasswordHint, true, TextInputType.visiblePassword),
    ]);
    if (values == null) {
      return;
    }
    final [current, next] = values;
    try {
      await _reauthenticate(current);
      await _user.updatePassword(next);
      _say(l10n.passwordChanged);
    } on FirebaseAuthException catch (error) {
      _say(_authError(error));
    }
  }

  /// Asks to be sure (and for the password, as Firebase wants a fresh
  /// sign-in), then deletes the account's data and the account itself.
  Future<void> _deleteAccount(BuildContext context) async {
    final l10n = context.l10n;
    final auth = ref.read(firebaseAuthProvider);
    final current = auth.currentUser ?? widget.user;
    final email = current.email;
    final usesPassword =
        email != null &&
        current.providerData.any((p) => p.providerId == 'password');
    final password = TextEditingController();
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteAccount),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.deleteAccountBody),
            if (usesPassword) ...[
              const SizedBox(height: AppSpace.md),
              TextField(
                controller: password,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(hintText: l10n.confirmPasswordHint),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              l10n.deleteForever,
              style: TextStyle(color: AppColors.accent),
            ),
          ),
        ],
      ),
    );
    if (!(sure ?? false) || !context.mounted) {
      return;
    }
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final social = ref.read(socialProvider);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) =>
          Center(child: CircularProgressIndicator(color: AppColors.accent)),
    );
    String? failure;
    try {
      // Before deleting anything, so a wrong password changes nothing.
      if (usesPassword) {
        await current.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: email, password: password.text),
        );
      }
      await social.deleteAccountData(current.uid);
      await current.delete();
    } on FirebaseAuthException catch (error) {
      failure = switch (error.code) {
        'wrong-password' ||
        'invalid-credential' ||
        'missing-password' => l10n.errWrongCredentials,
        'too-many-requests' => l10n.errTooManyAttempts,
        'network-request-failed' => l10n.noConnection,
        'requires-recent-login' => l10n.errRecentLogin,
        _ => l10n.somethingWentWrong,
      };
    } catch (_) {
      failure = l10n.somethingWentWrong;
    }
    if (failure == null) {
      // Signed out now: back to the Account tab's sign-in form.
      navigator.popUntil((route) => route.isFirst);
    } else {
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(failure)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // Live, so a number verified here shows when coming back.
    final user = ref.watch(authStateProvider).value ?? widget.user;
    final phone = user.phoneNumber;
    final noPhone = phone == null || phone.isEmpty;
    final blocked = ref.watch(blockedIdsProvider).value ?? const <String>{};
    final me = user.uid;
    return Scaffold(
      body: GoldenHour(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.only(bottom: bottomBarClearance(context)),
            children: [
              PageHeader(
                leading: CircleIconButton(
                  icon: AppIcon('back', color: AppColors.ink),
                  semanticLabel: l10n.back,
                  background: AppColors.surface.withValues(alpha: .82),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                title: l10n.accountSettings,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.signInAndSecurity, style: AppText.overline()),
                    const SizedBox(height: 9),
                    Container(
                      decoration: GoldenHour.card(),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          _SettingRow(
                            iconWidget: Icon(
                              noPhone
                                  ? Icons.phone_iphone
                                  : Icons.verified_outlined,
                              size: 18,
                              color: AppColors.accent,
                            ),
                            iconBackground: noPhone
                                ? AppColors.background
                                : AppColors.successSoft,
                            title: noPhone ? l10n.phoneNumber : phone,
                            subtitle: noPhone
                                ? l10n.verifyWithSms
                                : l10n.verifiedTapToChange,
                            onTap: () => _verifyPhone(context),
                          ),
                          if (_usesPassword) ...[
                            const _RowDivider(),
                            _SettingRow(
                              iconWidget: Icon(
                                user.emailVerified
                                    ? Icons.mark_email_read_outlined
                                    : Icons.mark_email_unread_outlined,
                                size: 18,
                                color: AppColors.accent,
                              ),
                              iconBackground: user.emailVerified
                                  ? AppColors.successSoft
                                  : AppColors.background,
                              title: user.email!,
                              subtitle: user.emailVerified
                                  ? l10n.emailVerified
                                  : l10n.emailNotVerified,
                              onTap: _verifyEmail,
                            ),
                            const _RowDivider(),
                            _SettingRow(
                              iconWidget: Icon(
                                Icons.alternate_email,
                                size: 18,
                                color: AppColors.accent,
                              ),
                              iconBackground: AppColors.background,
                              title: l10n.changeEmail,
                              subtitle: l10n.changeEmailSubtitle,
                              onTap: _changeEmail,
                            ),
                            const _RowDivider(),
                            _SettingRow(
                              icon: 'lock',
                              iconBackground: AppColors.background,
                              title: l10n.changePassword,
                              subtitle: l10n.changePasswordSubtitle,
                              onTap: _changePassword,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.xxl),
                    Container(
                      decoration: GoldenHour.card(),
                      clipBehavior: Clip.antiAlias,
                      child: _SettingRow(
                        iconWidget: Icon(
                          Icons.block_rounded,
                          size: 18,
                          color: AppColors.accent,
                        ),
                        iconBackground: AppColors.background,
                        title: l10n.blockedUsers,
                        subtitle: l10n.blockedCount(blocked.length),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (ctx) => _BlockedScreen(me: me),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpace.xxl),
                    Container(
                      decoration: GoldenHour.card(),
                      clipBehavior: Clip.antiAlias,
                      child: _SettingRow(
                        iconWidget: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: AppColors.accent,
                        ),
                        title: l10n.deleteAccount,
                        subtitle: l10n.deleteAccountSubtitle,
                        onTap: () => _deleteAccount(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A dialog of text fields that pops with their trimmed values on Save.
/// It owns the controllers, so they outlive its closing animation.
class _FieldsDialog extends StatefulWidget {
  const _FieldsDialog({required this.title, required this.fields});

  final String title;
  final List<(String hint, bool secret, TextInputType type)> fields;

  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  late final _controllers = [
    for (final _ in widget.fields) TextEditingController(),
  ];

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (hint, secret, type)) in widget.fields.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.md),
          TextField(
            controller: _controllers[i],
            obscureText: secret,
            keyboardType: type,
            autocorrect: false,
            autofocus: i == 0,
            decoration: InputDecoration(hintText: hint),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(context.l10n.cancel),
      ),
      TextButton(
        onPressed: () =>
            Navigator.of(context)
                .pop([for (final c in _controllers) c.text.trim()]),
        child: Text(
          context.l10n.save,
          style: TextStyle(color: AppColors.accent),
        ),
      ),
    ],
  );
}

/// The people you blocked, each with a button to unblock them.
class _BlockedScreen extends ConsumerWidget {
  const _BlockedScreen({required this.me});

  final String me;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final blocked = ref.watch(blockedIdsProvider).value ?? const <String>{};
    return Scaffold(
      body: GoldenHour(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.only(bottom: bottomBarClearance(context)),
            children: [
              PageHeader(
                leading: CircleIconButton(
                  icon: AppIcon('back', color: AppColors.ink),
                  semanticLabel: l10n.back,
                  background: AppColors.surface.withValues(alpha: .82),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                title: l10n.blockedUsers,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
                child: Container(
                  decoration: GoldenHour.card(),
                  clipBehavior: Clip.antiAlias,
                  child: blocked.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            l10n.noBlockedUsers,
                            style: AppText.meta(),
                          ),
                        )
                      : Column(
                          children: [
                            for (final (i, uid) in blocked.indexed) ...[
                              if (i > 0) const _RowDivider(),
                              _BlockedRow(me: me, uid: uid),
                            ],
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Someone you blocked, with a button to unblock them.
class _BlockedRow extends ConsumerWidget {
  const _BlockedRow({required this.me, required this.uid});

  final String me;
  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider(uid)).value;
    final name = profile?.name ?? '';
    return SizedBox(
      height: 64,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.accentSoft,
              child: Text(
                name.isEmpty ? '?' : name[0].toUpperCase(),
                style: AppText.bodyStrong(color: AppColors.accent),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.bodyStrong(),
                  ),
                  if (profile != null && profile.username.isNotEmpty)
                    Text(
                      '@${profile.username}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.meta(),
                    ),
                ],
              ),
            ),
            TextButton(
              onPressed: () =>
                  toggleBlock(ref, me: me, other: uid, blocked: true),
              child: Text(
                context.l10n.unblock,
                style: AppText.label(color: AppColors.accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "A little help?" on gradient green.
class _HelpCard extends StatelessWidget {
  const _HelpCard({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF2A7C13), Color(0xFF4E9E33)],
      ),
      borderRadius: BorderRadius.circular(22),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF2A7C13).withValues(alpha: .3),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const AppIcon('help', size: 22, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: AppText.bodyStrong(color: Colors.white)
                      .copyWith(fontSize: 15),
                ),
              ),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 18,
                color: Colors.white,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsetsDirectional.only(start: 60, end: 16),
    child: Divider(height: 1),
  );
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    this.icon,
    this.iconWidget,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.iconBackground,
  });

  /// Design icon name, or [iconWidget] for one the design doesn't have.
  final String? icon;
  final Widget? iconWidget;
  final String title;
  final String? subtitle;
  final Color? iconBackground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.accentSoft,
                        AppColors.isDark
                            ? AppColors.surface
                            : const Color(0xFFFFF1D6),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child:
                        iconWidget ??
                        AppIcon(icon!, size: 18, color: AppColors.accent),
                  ),
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppText.row()),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: AppText.meta().copyWith(fontSize: 12),
                        ),
                    ],
                  ),
                ),
                const AppIcon('chevron_small'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
