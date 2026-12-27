import 'package:flutter/material.dart';

import 'app/theme.dart';
import 'features/catalog/presentation/browse_screen.dart';

void main() => runApp(const ExaHubApp());

class ExaHubApp extends StatelessWidget {
  const ExaHubApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ExaHub',
    debugShowCheckedModeBanner: false,
    locale: const Locale('en'),
    supportedLocales: const [Locale('en')],
    theme: buildAppTheme(),
    home: const BrowseScreen(),
    builder: (context, child) => Directionality(
      textDirection: TextDirection.ltr,
      child: child ?? const SizedBox.shrink(),
    ),
  );
}
