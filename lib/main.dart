import 'package:material_ui/material_ui.dart';

import 'core/api.dart';
import 'core/session.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final session = Session(Api());
  await session.restore();
  runApp(RestaurantApp(session: session));
}

/// Gives every screen the signed-in session.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.session, required super.child});

  final Session session;

  static Session of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.session;

  @override
  bool updateShouldNotify(AppScope oldWidget) => oldWidget.session != session;
}

const brandBlue = Color(0xFF1B27C1);
const brandOrange = Color(0xFFEA8B0F);

class RestaurantApp extends StatefulWidget {
  const RestaurantApp({super.key, required this.session});

  final Session session;

  @override
  State<RestaurantApp> createState() => _RestaurantAppState();
}

class _RestaurantAppState extends State<RestaurantApp> {
  final _navKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    widget.session.api.onUnauthorized = () async {
      await widget.session.logout(callServer: false);
      if (mounted) setState(() {});
    };
    widget.session.api.onOutletRejected = () async {
      await widget.session.resetOutlet();
      if (mounted) setState(() {});
    };
  }

  void _changed() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return AppScope(
      session: session,
      child: MaterialApp(
        navigatorKey: _navKey,
        title: 'Aristo Restaurant',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: brandBlue,
            secondary: brandOrange,
          ),
          useMaterial3: true,
        ),
        home: session.signedIn
            ? HomeShell(
                key: ValueKey('${session.user?.id}-${session.api.outletId}'),
                onLogout: _changed,
              )
            : LoginScreen(onLoggedIn: _changed),
      ),
    );
  }
}
