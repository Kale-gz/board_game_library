import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/l10n/app_localizations.dart';
import 'package:my_boardgame_app/models/theme_color.dart';
import 'package:my_boardgame_app/pages/home_page.dart';
import 'package:my_boardgame_app/services/analytics_service.dart';
import 'package:my_boardgame_app/services/collection_store.dart';
import 'package:my_boardgame_app/widgets/app_update_listener.dart';
import 'package:my_boardgame_app/widgets/game_cover.dart';

/// The app's own strings plus the Flutter, Material and Cupertino strings for
/// material_ui widgets. The generated AppLocalizations.localizationsDelegates
/// still lists flutter_localizations' delegates, whose Material and Cupertino
/// strings material_ui widgets cannot find, so Italian would fail there.
const appLocalizationsDelegates = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

class MeepleShelfApp extends StatefulWidget {
  const MeepleShelfApp({super.key, this.store, this.playLinks});

  final CollectionStore? store;

  /// Links to shared plays that open the app.
  final Stream<Uri>? playLinks;

  @override
  State<MeepleShelfApp> createState() => _MeepleShelfAppState();
}

class _MeepleShelfAppState extends State<MeepleShelfApp> {
  late final _store = widget.store ?? CollectionStore.local();
  late Future<void> _load = _store.load();
  final _analyticsObserver = AnalyticsService.observer;
  final _themes = <(ThemeColor, Brightness), ThemeData>{};

  @override
  void dispose() {
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  void _reload() {
    // A block body: an arrow would return the Future to setState, which
    // rejects it and skips the rebuild.
    setState(() {
      _load = _store.load();
    });
  }

  /// Themes are cached so rebuilding the app reuses the same instances.
  ThemeData _theme(Brightness brightness) {
    final color = _store.themeColor;
    return _themes.putIfAbsent((
      color,
      brightness,
    ), () => _shelfTheme(color, brightness));
  }

  Future<bool> _startFresh() async {
    final started = await _store.startFresh();
    if (started && mounted) _reload();
    return started;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _load,
      builder: (context, snapshot) {
        return ListenableBuilder(
          listenable: _store,
          builder: (context, _) => MaterialApp(
            onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
            debugShowCheckedModeBanner: false,
            locale: switch (_store.language) {
              'en' => const Locale('en'),
              'it' => const Locale('it'),
              _ => null,
            },
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: const [Locale('en'), Locale('it')],
            theme: _theme(Brightness.light),
            darkTheme: _theme(Brightness.dark),
            themeMode: switch (_store.appearance) {
              'light' => ThemeMode.light,
              'dark' => ThemeMode.dark,
              _ => ThemeMode.system,
            },
            // Every page, dialog and sheet can show the box photos of the
            // user's own games.
            builder: (context, child) => CoverPhotoScope(
              storage: _store.photoStorage,
              child: child ?? const SizedBox.shrink(),
            ),
            navigatorObservers: [
              if (_analyticsObserver != null) _analyticsObserver,
            ],
            home: switch (snapshot) {
              AsyncSnapshot(
                connectionState: ConnectionState.done,
                hasError: true,
              ) =>
                _LoadError(onRetry: _reload, onStartFresh: _startFresh),
              AsyncSnapshot(connectionState: ConnectionState.done) =>
                AppUpdateListener(
                  child: HomePage(store: _store, playLinks: widget.playLinks),
                ),
              _ => const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
            },
          ),
        );
      },
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry, required this.onStartFresh});

  final VoidCallback onRetry;
  final Future<bool> Function() onStartFresh;

  Future<void> _confirmStartFresh(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.startFreshTitle),
        content: Text(l10n.startFreshBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.startFreshConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final started = await onStartFresh();
    if (!context.mounted) return;
    if (!started) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.storageError)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.loadError, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: onRetry, child: Text(l10n.retry)),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _confirmStartFresh(context),
                child: Text(l10n.loadErrorStartFresh),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The default terracotta keeps its hand-tuned warm palette; other colours use
/// the palette Material generates from their seed.
ColorScheme _colorScheme(ThemeColor color, Brightness brightness) {
  final generated = ColorScheme.fromSeed(
    seedColor: color.seed,
    brightness: brightness,
  );
  if (color != ThemeColor.terracotta) return generated;
  final dark = brightness == Brightness.dark;
  return generated.copyWith(
    primary: dark ? const Color(0xFFFFB59B) : const Color(0xFF91472F),
    onPrimary: dark ? const Color(0xFF4A2315) : const Color(0xFFFFFAF5),
    primaryContainer: dark ? const Color(0xFF603725) : const Color(0xFFF6DED1),
    onPrimaryContainer: dark
        ? const Color(0xFFFFDBCC)
        : const Color(0xFF572A19),
    secondaryContainer: dark
        ? const Color(0xFF344631)
        : const Color(0xFFE3EAD7),
    onSecondaryContainer: dark
        ? const Color(0xFFE4EED9)
        : const Color(0xFF32432C),
    surface: dark ? const Color(0xFF231C19) : const Color(0xFFFBF5EC),
    onSurface: dark ? const Color(0xFFF6E8DC) : const Color(0xFF342821),
    onSurfaceVariant: dark ? const Color(0xFFD6C0B2) : const Color(0xFF68564B),
    surfaceContainer: dark ? const Color(0xFF302520) : const Color(0xFFF4E9DB),
    surfaceContainerLow: dark
        ? const Color(0xFF2B221E)
        : const Color(0xFFFFFAF4),
    surfaceContainerHighest: dark
        ? const Color(0xFF493A31)
        : const Color(0xFFEFE0D2),
    outlineVariant: dark ? const Color(0xFF5A483D) : const Color(0xFFE4D5C6),
  );
}

ThemeData _shelfTheme(ThemeColor color, Brightness brightness) {
  final scheme = _colorScheme(color, brightness);
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  TextStyle? heading(TextStyle? style) => style?.copyWith(
    fontFamily: 'serif',
    fontFamilyFallback: const ['Georgia', 'Times New Roman'],
    fontWeight: FontWeight.w700,
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displaySmall: heading(base.textTheme.displaySmall),
      headlineLarge: heading(base.textTheme.headlineLarge),
      headlineMedium: heading(base.textTheme.headlineMedium),
      headlineSmall: heading(base.textTheme.headlineSmall),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(18),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: scheme.secondaryContainer,
      elevation: 0,
    ),
    // Menus share the rounded corners of the app's cards and fields.
    popupMenuTheme: PopupMenuThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    ),
  );
}
