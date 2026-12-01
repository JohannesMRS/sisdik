import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'routes/app_router.dart';
import 'core/api_client.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final auth = AuthProvider();
  runApp(MyApp(auth: auth));
  auth.initialize();
}

class MyApp extends StatefulWidget {
  final AuthProvider auth;
  const MyApp({super.key, required this.auth});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  // Router dibuat sekali; perubahan status login ditangani lewat refreshListenable di createAppRouter.
  // Membuatnya ulang di setiap notifikasi (mis. foto profil dimuat) akan mereset navigasi pengguna.
  late final router = createAppRouter(widget.auth);

  @override
  void initState() {
    super.initState();
    ApiClient.onSessionExpired = () {
      widget.auth.expireSession();
      router.go('/session-expired');
    };
  }

  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: widget.auth,
    child: MaterialApp.router(
      title: 'SISDIK',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      routerConfig: router,
    ),
  );
}
