import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/services/play_photo_storage.dart';

/// Up to two initials from [name], such as "AL" for "Ada Lovelace".
String profileInitials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((word) => word.isNotEmpty)
    .take(2)
    .map((word) => String.fromCharCode(word.runes.first).toUpperCase())
    .join();

/// The user's photo in a circle, or their initials, or a person icon before
/// they set a name. It follows profile changes. Buttons around it describe
/// it to screen readers, so the avatar itself is left out.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.store, this.radius = 20});

  final CollectionStore store;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => _Avatar(
          // A new photo gets a new ID, so its bytes are loaded again.
          key: ValueKey(store.avatarPhotoId),
          photoId: store.avatarPhotoId,
          storage: store.photoStorage,
          initials: profileInitials(store.profileName),
          radius: radius,
        ),
      ),
    );
  }
}

class _Avatar extends StatefulWidget {
  const _Avatar({
    super.key,
    required this.photoId,
    required this.storage,
    required this.initials,
    required this.radius,
  });

  final String? photoId;
  final PlayPhotoStorage storage;
  final String initials;
  final double radius;

  @override
  State<_Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<_Avatar> {
  late final Future<Uint8List?>? _photo = switch (widget.photoId) {
    final id? => _read(id),
    null => null,
  };

  /// A missing or unreadable photo falls back to the initials.
  Future<Uint8List?> _read(String id) async {
    try {
      return await widget.storage.read(id);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = widget.radius;
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: colors.primaryContainer,
      foregroundColor: colors.onPrimaryContainer,
      child: widget.initials.isEmpty
          ? Icon(Icons.person_outline, size: radius)
          : Text(
              widget.initials,
              // The circle does not grow with the text size.
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: radius * 0.8,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
    final photo = _photo;
    if (photo == null) return fallback;
    return FutureBuilder<Uint8List?>(
      future: photo,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return fallback;
        return CircleAvatar(
          radius: radius,
          backgroundImage: MemoryImage(bytes),
        );
      },
    );
  }
}
