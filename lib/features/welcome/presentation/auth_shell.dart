import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'welcome_theme.dart';

/// Shared responsive shell for the entry forms. Authentication stays in its screens.
class AuthShell extends StatelessWidget {
  const AuthShell({required this.heading, required this.subtitle, required this.children, this.backRoute = '/', super.key});

  final String heading;
  final String subtitle;
  final List<Widget> children;
  final String backRoute;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: WelcomeStyle.pale,
        body: SafeArea(
          child: LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final padding = wide ? 36.0 : 20.0;
            return SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Padding(
                    padding: EdgeInsets.all(padding),
                    child: Column(children: [
                      Row(children: [
                        const ClubOsWordmark(),
                        const Spacer(),
                        TextButton.icon(style: TextButton.styleFrom(foregroundColor: WelcomeStyle.ink), onPressed: () => context.go(backRoute), icon: const Icon(Icons.arrow_back, size: 17), label: const Text('Back')),
                      ]),
                      const SizedBox(height: 24),
                      if (wide)
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: SizedBox(height: 580, child: _sidePanel())),
                          const SizedBox(width: 32),
                          Expanded(child: _form(context)),
                        ])
                      else
                        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 540), child: _form(context)),
                    ]),
                  ),
                ),
              ),
            );
          }),
        ),
      );

  Widget _sidePanel() => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(fit: StackFit.expand, children: [
          const SportPhoto(),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x100B1926), Color(0xEB0B1926)]))),
          Positioned(left: 30, right: 30, bottom: 36, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const ClubOsWordmark(light: true),
            const SizedBox(height: 20),
            Text('Your club.\nOne platform.', style: WelcomeStyle.title(40, color: Colors.white)),
            const SizedBox(height: 15),
            Text('The digital workspace for sports clubs.', style: WelcomeStyle.paragraph(color: const Color(0xFFC5D2DA))),
          ])),
        ]),
      );

  Widget _form(BuildContext context) => Theme(
        data: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: WelcomeStyle.ink),
          filledButtonTheme: FilledButtonThemeData(style: WelcomeStyle.primary()),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: WelcomeStyle.pale,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: WelcomeStyle.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: WelcomeStyle.ink, width: 1.8)),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: WelcomeStyle.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(heading, style: WelcomeStyle.title(33)),
            const SizedBox(height: 9),
            Text(subtitle, style: WelcomeStyle.paragraph()),
            const SizedBox(height: 25),
            ...children,
          ]),
        ),
      );
}
