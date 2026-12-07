import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'game/storage/persistence.dart';
import 'ui/handheld_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0B0D13),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final store = PersistenceStore();
  await store.init();

  runApp(SunsetRedlineApp(store: store));
}

class SunsetRedlineApp extends StatelessWidget {
  final PersistenceStore store;

  const SunsetRedlineApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'SUNSET REDLINE',
      color: const Color(0xFF0B0D13),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) {
        return PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        );
      },
      home: HandheldScreen(store: store),
    );
  }
}
