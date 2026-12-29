import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:my_boardgame_app/models/shared_play.dart';

/// Links to shared plays that open the app: the one it was started with,
/// then any that arrive while it runs. Events wait until someone listens.
/// Platforms without app links (or tests) simply give none.
Stream<Uri> incomingPlayLinks() {
  final controller = StreamController<Uri>();
  void add(Uri uri) {
    if (uri.scheme == SharedPlay.scheme) controller.add(uri);
  }

  try {
    final links = AppLinks();
    unawaited(
      links.getInitialLink().then(
        (uri) {
          if (uri != null) add(uri);
        },
        onError: (Object error) =>
            debugPrint('Could not read the starting link: $error'),
      ),
    );
    // On newer versions this may repeat the starting link; the home page
    // ignores a repeat that arrives right away.
    links.uriLinkStream.listen(
      add,
      onError: (Object error) => debugPrint('Could not read a link: $error'),
    );
  } catch (error) {
    debugPrint('Links are not available: $error');
  }
  return controller.stream;
}
