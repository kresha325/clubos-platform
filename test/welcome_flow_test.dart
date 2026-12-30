import 'package:clubos_platform/features/welcome/presentation/landing_screen.dart';
import 'package:clubos_platform/features/welcome/presentation/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

GoRouter _router(String initialLocation) => GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(path: '/', builder: (context, state) => LandingScreen(locale: state.uri.queryParameters['lang'] ?? 'en')),
        GoRoute(path: '/onboarding', builder: (context, state) => OnboardingScreen(locale: state.uri.queryParameters['lang'] ?? 'en')),
        GoRoute(path: '/register', builder: (context, state) => const Scaffold(body: Text('Registration route'))),
        GoRoute(path: '/sign-in', builder: (context, state) => const Scaffold(body: Text('Sign-in route'))),
      ],
    );

void main() {
  testWidgets('landing CTA opens onboarding, next/back and registration work', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = _router('/');
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Your club.\nOne platform.'), findsOneWidget);
    expect(find.byWidgetPredicate((widget) => widget is Image && widget.image is AssetImage && (widget.image as AssetImage).assetName == 'assets/images/clubos_shield.png'), findsWidgets);
    await tester.tap(find.text('Start building'));
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 3'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 3'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-back')));
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 3'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('Step 3 of 3'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-next')));
    await tester.pumpAndSettle();
    expect(find.text('Registration route'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile Albanian landing and onboarding render without overflow', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = _router('/?lang=sq');
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Klubi yt.\nNjë platformë.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Fillo ndërtimin'));
    await tester.pumpAndSettle();
    expect(find.text('Hapi 1 nga 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(find.text('Registration route'), findsOneWidget);
  });

  testWidgets('sign-in link preserves the existing authentication path', (tester) async {
    final router = _router('/');
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign in').first);
    await tester.pumpAndSettle();
    expect(find.text('Sign-in route'), findsOneWidget);
  });
}
