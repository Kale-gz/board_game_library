import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/data/board_game_catalogue.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/profile_stats.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_photo_picker.dart';
import 'package:my_boardgame_app/widgets/page_content.dart';
import 'package:my_boardgame_app/widgets/profile_avatar.dart';
import 'package:my_boardgame_app/widgets/stat_grid.dart';
import 'package:my_boardgame_app/widgets/text_entry_dialog.dart';

enum _PhotoAction { choose, remove }

/// The user's avatar and name, and totals across all their plays. The name
/// is how the app finds the user among a play's players.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.store, this.pickAvatar});

  final CollectionStore store;

  /// Picks the avatar photo, or returns null when cancelled; the device's
  /// gallery by default.
  final Future<Uint8List?> Function()? pickAvatar;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _choosingPhoto = false;

  Future<void> _editName() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => TextEntryDialog(
        title: l10n.profileName,
        initial: widget.store.profileName,
        helper: l10n.profileNameHelper,
        capitalization: TextCapitalization.words,
      ),
    );
    if (name == null) return;
    final saved = await widget.store.setProfileName(name);
    if (!saved && messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
    }
  }

  /// Without a photo there is nothing to remove, so the gallery opens
  /// straight away.
  Future<void> _changePhoto() async {
    if (widget.store.avatarPhotoId == null) return _choosePhoto();
    final l10n = AppLocalizations.of(context);
    final action = await showModalBottomSheet<_PhotoAction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(l10n.profileChoosePhoto),
                onTap: () => Navigator.of(context).pop(_PhotoAction.choose),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(l10n.profileRemovePhoto),
                onTap: () => Navigator.of(context).pop(_PhotoAction.remove),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case _PhotoAction.choose:
        await _choosePhoto();
      case _PhotoAction.remove:
        await _removePhoto();
      case null:
        break;
    }
  }

  Future<void> _choosePhoto() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _choosingPhoto = true);
    try {
      final photo = await (widget.pickAvatar ?? PlayPhotoPicker.pickAvatar)();
      if (photo == null) return;
      final saved = await widget.store.setAvatar(photo);
      if (!saved && messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
      }
    } catch (_) {
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.profilePhotoError)));
      }
    } finally {
      if (mounted) setState(() => _choosingPhoto = false);
    }
  }

  Future<void> _removePhoto() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final removed = await widget.store.removeAvatar();
    if (!removed && messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.storageError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final store = widget.store;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.profile)),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final name = store.profileName;
          final stats = ProfileStats.of(store.plays, name);
          return PageContent(
            children: [
              Center(
                child: _AvatarButton(
                  store: store,
                  onPressed: _choosingPhoto ? null : _changePhoto,
                ),
              ),
              const SizedBox(height: 16),
              if (name.isEmpty)
                _NamePrompt(onAdd: _editName)
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    IconButton(
                      onPressed: _editName,
                      tooltip: l10n.profileEditName,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ],
                ),
              const SizedBox(height: 28),
              Semantics(
                header: true,
                child: Text(
                  l10n.profileStats,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 12),
              if (stats.plays == 0)
                Text(
                  l10n.profileNoPlays,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else ...[
                StatGrid(values: _statValues(l10n, stats)),
                const SizedBox(height: 8),
                Text(
                  l10n.detailStatisticsHint,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  List<StatValue> _statValues(AppLocalizations l10n, ProfileStats stats) {
    final topGame = switch (stats.topGameId) {
      final id? => catalogueGameById(id),
      null => null,
    };
    final topOpponent = stats.topOpponent;
    final winRate = stats.winRatePercent;
    return [
      (label: l10n.detailTotalPlays, value: '${stats.plays}'),
      (label: l10n.detailWins, value: '${stats.wins}'),
      (
        label: l10n.detailWinRate,
        value: winRate == null
            ? l10n.detailNoRecordedOutcome
            : l10n.detailPercent(winRate),
      ),
      (
        label: l10n.detailRecordedTime,
        value: formatPlayTime(l10n, stats.minutes),
      ),
      (label: l10n.profileGames, value: '${stats.games}'),
      if (topGame != null)
        (label: l10n.profileTopGame(stats.topGamePlays), value: topGame.title),
      if (topOpponent != null)
        (
          label: l10n.profileTopOpponent(stats.topOpponentPlays),
          value: topOpponent,
        ),
    ];
  }
}

/// The large avatar, with a camera badge that invites changing it.
class _AvatarButton extends StatelessWidget {
  const _AvatarButton({required this.store, required this.onPressed});

  final CollectionStore store;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      onPressed: onPressed,
      tooltip: store.avatarPhotoId == null
          ? l10n.profileChoosePhoto
          : l10n.profileChangePhoto,
      padding: EdgeInsets.zero,
      icon: Stack(
        children: [
          ProfileAvatar(store: store, radius: 48),
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: CircleAvatar(
              radius: 16,
              backgroundColor: colors.primary,
              foregroundColor: colors.onPrimary,
              child: const Icon(Icons.photo_camera_outlined, size: 18),
            ),
          ),
        ],
      ),
    );
  }
}

/// Explains why the name matters until the user sets it.
class _NamePrompt extends StatelessWidget {
  const _NamePrompt({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(l10n.profileNameWhy, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.profileAddName),
            ),
          ],
        ),
      ),
    );
  }
}
