import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'core/config/cloudinary_config.dart';
import 'core/routes/app_pages.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await CloudinaryConfig.init();
  runApp(const GudangkuApp());
}

class GudangkuApp extends StatelessWidget {
  const GudangkuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Gudangku',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: AppPages.initial,
      getPages: AppPages.routes,
    );
  }
}
