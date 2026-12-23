import 'package:flutter/material.dart';

import '../../../core/firebase/cloud_account.dart';
import 'package:flutter/services.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/dark_mode_toggle.dart';
import '../../../core/theme/theme_scope.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/screens/forgot_password_screen.dart';
import '../../messages/data/messages_repository.dart';
import '../../messages/models/app_notification.dart';
import '../../messages/models/conversation.dart';
import '../../messages/screens/conversation_detail_screen.dart';
import '../../messages/screens/notifications_screen.dart';
import '../../messages/widgets/messages_header.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/loading_dots.dart';
import '../../../shared/widgets/press_feedback.dart';
import '../../../shared/widgets/motion.dart';

/// Full Settings page, opened from the gear on Profile.
///
/// Restored from the earlier local Settings screen (saved in the
/// "checkpoint before demo-scope cleanup" stash) and connected to the
/// current app: Zainab's Dark Mode tile and Notifications screen, the
/// existing password reset flow, the Clicks Team chat and Logout.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.name,
    required this.email,
    this.authRepository,
    this.messagesRepository,
    this.notifications,
    this.onSignOut,
    this.onDeleteAccount,
    super.key,
  });

  final String name;
  final String email;
  final AuthRepository? authRepository;
  final MessagesRepository? messagesRepository;

  /// Defaults to the app-wide [appNotifications] shared with the bells.
  final NotificationsController? notifications;

  /// Clears the session; the app then shows the signed-out screen.
  final Future<void> Function()? onSignOut;

  /// Deletes the account everywhere, then signs out.
  final Future<void> Function({String? password})? onDeleteAccount;

  NotificationsController get _notifications =>
      notifications ?? appNotifications;

  void _openChangePassword(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ForgotPasswordScreen(
          authRepository: authRepository,
          changePassword: true,
        ),
      ),
    );
  }

  void _openNotifications(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationsScreen(
          controller: _notifications,
          messagesRepository: messagesRepository,
        ),
      ),
    );
  }

  /// Help opens the customer's Clicks Team conversation.
  Future<void> _openHelp(BuildContext context) async {
    final repository = messagesRepository!;
    final Conversation conversation;
    // Show bouncing dots while the team chat is found.
    final navigator = Navigator.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: LoadingView(label: 'Opening your team chat'),
      ),
    );
    try {
      final live = await repository.list();
      navigator.pop();
      if (live.isEmpty) return;
      conversation = live.first;
    } on Exception catch (error) {
      navigator.pop();
      if (!context.mounted) return;
      showAppAlert(context, friendlyError(error));
      return;
    }
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationDetailScreen(
          conversation: conversation,
          repository: repository,
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again on this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm-logout'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    // Close Settings (and anything above the app shell) first.
    Navigator.of(context).popUntil((route) => route.isFirst);
    await onSignOut!();
  }

  /// Asks "Are you sure?", then deletes the account. On success the app
  /// signs out and shows the welcome screen.
  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final colors = context.colors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'Are you sure you want to delete your account? Your profile, '
          'orders, chats and files will be deleted permanently. This cannot '
          'be undone.',
        ),
        actions: [
          TextButton(
            key: const ValueKey('cancel-delete-account'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm-delete-account'),
            style: FilledButton.styleFrom(backgroundColor: colors.danger),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final navigator = Navigator.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: LoadingView(label: 'Deleting your account'),
      ),
    );
    String? password;
    while (true) {
      try {
        await onDeleteAccount!(password: password);
        break;
      } on PasswordNeeded {
        // Firebase wants the password again before deleting.
        navigator.pop();
        if (!context.mounted) return;
        password = await _askPassword(context);
        if (password == null || !context.mounted) return;
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const PopScope(
            canPop: false,
            child: LoadingView(label: 'Deleting your account'),
          ),
        );
      } on Exception catch (error) {
        navigator.pop();
        if (context.mounted) showAppAlert(context, friendlyError(error));
        return;
      }
    }
    // Signed out: close Settings and the loading view.
    navigator.popUntil((route) => route.isFirst);
  }

  /// Asks for the password before deleting; null if the person cancels.
  Future<String?> _askPassword(BuildContext context) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Enter your password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('For your security, confirm it is you.'),
            const SizedBox(height: 14),
            TextField(
              key: const ValueKey('delete-account-password'),
              controller: controller,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Password'),
              onSubmitted: (value) =>
                  Navigator.pop(dialogContext, value.isEmpty ? null : value),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('delete-account-password-ok'),
            style: FilledButton.styleFrom(
              backgroundColor: context.colors.danger,
            ),
            onPressed: () => Navigator.pop(
              dialogContext,
              controller.text.isEmpty ? null : controller.text,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: colors.background,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            MessagesHeader(
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.paddingOf(context).top + 14,
                20,
                22,
              ),
              child: const Row(
                children: [
                  HeaderBackButton(),
                  SizedBox(width: 14),
                  WordReveal(
                    'Settings',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: staggered([
                  _AccountCard(name: name, email: email),
                  const SizedBox(height: 24),
                  const _SectionTitle('Account'),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: AppIcons.key,
                    title: 'Change Password',
                    subtitle: 'We email you a secure reset link',
                    onTap: authRepository == null
                        ? null
                        : () => _openChangePassword(context),
                  ),
                  if (ThemeScope.maybeOf(context) != null) ...[
                    const SizedBox(height: 10),
                    const DarkModeTile(),
                  ],
                  const SizedBox(height: 22),
                  const _SectionTitle('Notifications'),
                  const SizedBox(height: 10),
                  ValueListenableBuilder<List<AppNotification>>(
                    valueListenable: _notifications,
                    builder: (context, _, _) {
                      final unread = _notifications.unreadCount;
                      return _SettingsRow(
                        icon: AppIcons.notifications,
                        title: 'Notifications',
                        subtitle: unread == 0
                            ? 'You are all caught up'
                            : '$unread unread',
                        onTap: () => _openNotifications(context),
                      );
                    },
                  ),
                  const SizedBox(height: 22),
                  const _SectionTitle('Help'),
                  const SizedBox(height: 10),
                  _SettingsRow(
                    icon: AppIcons.chat,
                    title: 'Get Help',
                    subtitle: 'Chat with the Clicks Team',
                    onTap: messagesRepository == null
                        ? null
                        : () => _openHelp(context),
                  ),
                  const SizedBox(height: 12),
                  _SettingsRow(
                    key: const ValueKey('settings-licences'),
                    icon: AppIcons.info,
                    title: 'Licences',
                    subtitle: 'Open-source software used in the app',
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'Clicksone',
                    ),
                  ),
                  const SizedBox(height: 22),
                  _SettingsRow(
                    key: const ValueKey('settings-logout'),
                    icon: AppIcons.logout,
                    title: 'Logout',
                    subtitle: 'Sign out of this device',
                    destructive: true,
                    onTap: onSignOut == null
                        ? null
                        : () => _confirmLogout(context),
                  ),
                  if (onDeleteAccount != null) ...[
                    const SizedBox(height: 10),
                    _SettingsRow(
                      key: const ValueKey('settings-delete-account'),
                      icon: AppIcons.delete,
                      title: 'Delete Account',
                      subtitle: 'Permanently remove your account and data',
                      destructive: true,
                      onTap: () => _confirmDeleteAccount(context),
                    ),
                  ],
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.name, required this.email});

  final String name;
  final String email;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: colors.edgeBorder,
        boxShadow: [
          BoxShadow(
            color: colors.shadow,
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          LetterAvatar(label: initial, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: colors.mutedText, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Text(
    title.toUpperCase(),
    style: TextStyle(
      color: context.colors.mutedText,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
    ),
  );
}

/// Same shape as Zainab's [DarkModeTile], so the rows line up.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.destructive = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = onTap != null;
    final accent = destructive ? colors.danger : colors.accentText;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: colors.edgeSide,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: withSelectHaptic(onTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: destructive
                        ? colors.danger.withValues(alpha: 0.12)
                        : colors.primarySoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: accent, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: destructive ? colors.danger : colors.text,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: colors.mutedText, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(AppIcons.forward, color: colors.mutedText, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
