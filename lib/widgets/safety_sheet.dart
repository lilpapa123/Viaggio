import 'package:favorite_places/l10n/l10n.dart';
import 'package:favorite_places/models/place.dart';
import 'package:favorite_places/providers/auth_provider.dart';
import 'package:favorite_places/providers/social_provider.dart';
import 'package:favorite_places/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Report and Block for someone else's profile, or for their [place] when
/// it is given.
void showSafetySheet(
  BuildContext context, {
  required String uid,
  Place? place,
}) {
  showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => _SafetySheet(uid: uid, place: place),
  );
}

class _SafetySheet extends ConsumerWidget {
  const _SafetySheet({required this.uid, this.place});

  final String uid;
  final Place? place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final me = ref.watch(authStateProvider.select((a) => a.value?.uid));
    final blocked = ref.watch(blockedIdsProvider).value?.contains(uid) ?? false;
    final name = ref.watch(profileProvider(uid)).value?.name ?? '';
    // Messages show on the screen under this sheet, which outlives it.
    final messenger = ScaffoldMessenger.of(context);
    if (me == null) {
      return const SizedBox.shrink();
    }
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(Icons.flag_outlined, color: AppColors.accent),
            title: Text(place == null ? l10n.reportAccount : l10n.reportPost),
            onTap: () async {
              final navigator = Navigator.of(context);
              final reason = await showModalBottomSheet<ReportReason>(
                context: context,
                useRootNavigator: true,
                builder: (ctx) => const _ReasonSheet(),
              );
              if (reason == null) {
                return;
              }
              try {
                await report(
                  ref,
                  reporter: me,
                  uid: uid,
                  placeId: place?.id,
                  reason: reason,
                );
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.reportSent)),
                );
              } catch (_) {
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.somethingWentWrong)),
                );
              }
              // Only now: ref stops working once this sheet is gone.
              navigator.pop();
            },
          ),
          ListTile(
            leading: Icon(
              blocked ? Icons.lock_open_rounded : Icons.block_rounded,
              color: AppColors.accent,
            ),
            title: Text(blocked ? l10n.unblock : l10n.block),
            onTap: () async {
              final navigator = Navigator.of(context);
              if (!blocked) {
                final sure = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text(l10n.blockConfirm(name)),
                    content: Text(l10n.blockBody),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: Text(l10n.cancel),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: Text(
                          l10n.block,
                          style: TextStyle(color: AppColors.accent),
                        ),
                      ),
                    ],
                  ),
                );
                if (!(sure ?? false)) {
                  return;
                }
              }
              try {
                await toggleBlock(ref, me: me, other: uid, blocked: blocked);
              } catch (_) {
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.somethingWentWrong)),
                );
              }
              navigator.pop();
            },
          ),
        ],
      ),
    );
  }
}

class _ReasonSheet extends StatelessWidget {
  const _ReasonSheet();

  static String _label(AppLocalizations l10n, ReportReason reason) =>
      switch (reason) {
        ReportReason.spam => l10n.reasonSpam,
        ReportReason.inappropriate => l10n.reasonInappropriate,
        ReportReason.harassment => l10n.reasonHarassment,
        ReportReason.other => l10n.reasonOther,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              0,
              AppSpace.page,
              AppSpace.sm,
            ),
            child: Text(l10n.reportWhy, style: AppText.title()),
          ),
          for (final reason in ReportReason.values)
            ListTile(
              title: Text(_label(l10n, reason)),
              onTap: () => Navigator.of(context).pop(reason),
            ),
        ],
      ),
    );
  }
}
