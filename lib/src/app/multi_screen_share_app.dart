part of '../../mss_package.dart';

class MultiScreenShareApp extends StatelessWidget {
  const MultiScreenShareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mago Screen Share',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff2563eb),
          brightness: Brightness.dark,
        ),
        fontFamily: 'HankenGrotesk',
        scaffoldBackgroundColor: const Color(0xff0b1020),
        useMaterial3: true,
      ),
      onGenerateRoute: _generateRoute,
    );
  }
}

Route<void> _generateRoute(RouteSettings settings) {
  final uri = Uri.parse(settings.name ?? '/');
  final code = _connectionCodeFromUri(uri);

  return MaterialPageRoute(
    settings: settings,
    builder: (_) {
      switch (_routeRoot(uri)) {
        case '/host':
          return HostPage(
            connectionCode: code ?? _generateCode(),
            tokenEndpoint: _tokenEndpoint,
            initialManualDisplayShares: !_queryBool(uri, const [
              'auto-start',
              'autoStart',
              'autostart',
            ], defaultValue: true),
            initialPinRequired: _queryBool(
              uri,
              const ['pinrequired', 'pinRequired', 'pin-required'],
              defaultValue: !_queryFlag(uri, const [
                'disablePin',
                'noPin',
                'pinDisabled',
              ]),
            ),
          );
        case '/':
        case '/client':
          if (!kIsWeb) {
            return const UnsupportedClientPage();
          }
          return ClientPage(
            initialConnectionCode: code,
            tokenEndpoint: _tokenEndpoint,
            autoStart: _queryFlag(uri, const [
              'start',
              'autostart',
              'autoStart',
              'share',
            ]),
          );
        default:
          if (!kIsWeb) {
            return HostPage(
              connectionCode: code ?? _generateCode(),
              tokenEndpoint: _tokenEndpoint,
              initialManualDisplayShares: false,
              initialPinRequired: true,
            );
          }
          return ClientPage(
            initialConnectionCode: code,
            tokenEndpoint: _tokenEndpoint,
            autoStart: _queryFlag(uri, const [
              'start',
              'autostart',
              'autoStart',
              'share',
            ]),
          );
      }
    },
  );
}
