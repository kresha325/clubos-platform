import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme.dart';

class ClubOsApp extends ConsumerWidget {
  const ClubOsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'ClubOS',
      debugShowCheckedModeBanner: false,
      theme: ClubOsTheme.light,
      darkTheme: ClubOsTheme.dark,
      routerConfig: appRouter,
    );
  }
}
