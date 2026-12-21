import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'config/app_meta.dart';
import 'controllers/editor_controller.dart';
import 'screens/home_screen.dart';
import 'services/platform_video_helper.dart';
import 'theme/editor_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (PlatformVideoHelper.isMobile) {
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: EditorTheme.bgDark,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }
  runApp(const CutCraftApp());
}

class CutCraftApp extends StatelessWidget {
  const CutCraftApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EditorController()..initialize(),
      child: MaterialApp(
        title: AppMeta.appName,
        debugShowCheckedModeBanner: false,
        theme: EditorTheme.darkTheme,
        home: const HomeScreen(),
      ),
    );
  }
}
