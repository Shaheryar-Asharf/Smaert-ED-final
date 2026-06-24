import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'providers/chat_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/voice_provider.dart';
import 'screens/splash_screen.dart';
import 'services/voice_manager.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  await Supabase.initialize(
    url: 'https://vargyouzdgtgzklgrwqf.supabase.co',
    anonKey: 'sb_publishable_tdZ5kPSItYkf-CrNzfW_Dw_4zrqlRG0',
  );

  runApp(const SmartEDApp());
}

final supabase = Supabase.instance.client;

class SmartEDApp extends StatelessWidget {
  const SmartEDApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => VoiceProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) {
          final lightText = GoogleFonts.interTextTheme();
          final darkText =
              GoogleFonts.interTextTheme(ThemeData.dark().textTheme);
          return MaterialApp(
            title: 'SmartED',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(lightText),
            darkTheme: AppTheme.dark(darkText),
            themeMode: theme.materialMode,
            home: const SplashScreen(),
            navigatorObservers: [VoiceManager.routeObserver],
          );
        },
      ),
    );
  }
}
