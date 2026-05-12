import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/design_system.dart';
import 'core/providers.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait orientation for mobile
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Dark status bar style
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF050912),
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  runApp(const FaceIDApp());
}

class FaceIDApp extends StatelessWidget {
  const FaceIDApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => EnrollProvider()),
      ],
      child: MaterialApp(
        title: 'FaceID — InsightFace',
        debugShowCheckedModeBanner: false,
        theme: DS.theme,
        home: const HomeScreen(),
      ),
    );
  }
}
