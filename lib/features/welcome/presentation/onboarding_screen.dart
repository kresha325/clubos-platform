import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'welcome_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({this.locale = 'en', super.key});
  final String locale;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _index = 0;
  WelcomeCopy get copy => WelcomeCopy(widget.locale);

  List<_OnboardingStep> get _steps => [
        _OnboardingStep(
          icon: Icons.public_outlined,
          heading: copy.pick('A digital home for your club.', 'Një shtëpi digjitale për klubin.'),
          description: copy.pick('Give supporters a place to discover your club. Create and publish your own club website from the same workspace.', 'Jepu mbështetësve një vend ku të zbulojnë klubin. Krijo dhe publiko faqen e klubit nga e njëjta hapësirë.'),
          items: [copy.pick('Club identity & information', 'Identiteti dhe informacionet'), copy.pick('Public club website', 'Faqja publike e klubit'), copy.pick('Content management', 'Menaxhimi i përmbajtjes')],
        ),
        _OnboardingStep(
          icon: Icons.groups_outlined,
          heading: copy.pick('Bring your people together.', 'Bashko njerëzit e klubit.'),
          description: copy.pick('Keep coaches, administrators, teams and players organized. Give everyone a clear role in your club workspace.', 'Organizo trajnerët, administratorët, ekipet dhe lojtarët. Cakto role të qarta për secilin në hapësirën e klubit.'),
          items: [copy.pick('Teams & age categories', 'Ekipet dhe kategoritë'), copy.pick('Coaches & player profiles', 'Profilet e trajnerëve dhe lojtarëve'), copy.pick('Staff roles & invitations', 'Rolet dhe ftesat e stafit')],
        ),
        _OnboardingStep(
          icon: Icons.calendar_month_outlined,
          heading: copy.pick('Be ready for every match.', 'Përgatitu për çdo ndeshje.'),
          description: copy.pick('Plan training, record attendance, schedule fixtures and follow your club through the season.', 'Planifiko stërvitjet, regjistro prezencën, cakto ndeshjet dhe ndiq klubin gjatë sezonit.'),
          items: [copy.pick('Training calendar', 'Kalendari i stërvitjeve'), copy.pick('Matches & results', 'Ndeshjet dhe rezultatet'), copy.pick('Leagues & standings', 'Ligat dhe renditja')],
        ),
      ];

  void _next() {
    if (_index == _steps.length - 1) {
      context.go('/register');
    } else {
      setState(() => _index++);
    }
  }

  void _back() {
    if (_index == 0) {
      context.go(copy.route('/'));
    } else {
      setState(() => _index--);
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_index];
    return Scaffold(
      backgroundColor: WelcomeStyle.pale,
      body: SafeArea(
        child: LayoutBuilder(builder: (context, constraints) {
          final wide = constraints.maxWidth >= 850;
          return SingleChildScrollView(
            key: const Key('onboarding-scroll'),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        InkWell(onTap: () => context.go(copy.route('/')), borderRadius: BorderRadius.circular(8), child: const ClubOsWordmark()),
                        const Spacer(),
                        TextButton(style: TextButton.styleFrom(foregroundColor: WelcomeStyle.ink), onPressed: () => context.go('/sign-in'), child: Text(copy.pick('Sign in', 'Hyr'))),
                        TextButton(style: TextButton.styleFrom(foregroundColor: WelcomeStyle.ink), key: const Key('onboarding-skip'), onPressed: () => context.go('/register'), child: Text(copy.pick('Skip', 'Kalo'))),
                      ]),
                      SizedBox(height: wide ? 36 : 20),
                      if (wide)
                        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                          Expanded(child: SizedBox(height: 550, child: _visual(step))),
                          const SizedBox(width: 52),
                          Expanded(child: _content(step, true)),
                        ])
                      else ...[
                        SizedBox(height: 250, child: _visual(step)),
                        const SizedBox(height: 26),
                        _content(step, false),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _content(_OnboardingStep step, bool wide) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            for (var i = 0; i < _steps.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: i == _index ? 36 : 12,
                height: 7,
                margin: const EdgeInsets.only(right: 7),
                decoration: BoxDecoration(color: i == _index ? WelcomeStyle.ink : WelcomeStyle.line, borderRadius: BorderRadius.circular(10)),
              ),
            const SizedBox(width: 8),
            Text(copy.pick('Step ${_index + 1} of ${_steps.length}', 'Hapi ${_index + 1} nga ${_steps.length}'), key: const Key('onboarding-progress'), style: const TextStyle(color: WelcomeStyle.muted, fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 20),
          Text(step.heading, key: ValueKey('onboarding-heading-$_index'), style: WelcomeStyle.title(wide ? 48 : 34)),
          const SizedBox(height: 16),
          Text(step.description, style: WelcomeStyle.paragraph(size: 17)),
          const SizedBox(height: 22),
          for (final item in step.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                const Icon(Icons.check_circle_outline, color: Color(0xFF37763D), size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(item, style: const TextStyle(color: WelcomeStyle.ink, fontSize: 15, fontWeight: FontWeight.w600))),
              ]),
            ),
          const SizedBox(height: 18),
          Row(children: [
            OutlinedButton.icon(key: const Key('onboarding-back'), style: WelcomeStyle.secondary(), onPressed: _back, icon: const Icon(Icons.arrow_back, size: 18), label: Text(copy.pick('Back', 'Prapa'))),
            const SizedBox(width: 12),
            Expanded(child: FilledButton(key: const Key('onboarding-next'), style: WelcomeStyle.primary(), onPressed: _next, child: Text(_index == _steps.length - 1 ? copy.pick('Create account', 'Krijo llogari') : copy.pick('Continue', 'Vazhdo')))),
          ]),
        ],
      );

  Widget _visual(_OnboardingStep step) => ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: ColoredBox(
          color: WelcomeStyle.navy,
          child: Stack(fit: StackFit.expand, children: [
            if (_index == 0) ...[
              const SportPhoto(),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xDC0B1926)]))),
            ] else
              const DecoratedBox(decoration: BoxDecoration(gradient: RadialGradient(center: Alignment.topRight, radius: 1.25, colors: [Color(0xFF25523F), WelcomeStyle.navy]))),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: _index == 0 ? _websiteSample(step) : _index == 1 ? _teamSample(step) : _calendarSample(step),
              ),
            ),
          ]),
        ),
      );

  Widget _sampleCard({required IconData icon, required String label, required List<Widget> children}) => Container(
        constraints: const BoxConstraints(maxWidth: 330),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: const Color(0xF4152939), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF5A7181))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(icon, color: WelcomeStyle.lime, size: 22), const SizedBox(width: 9), Expanded(child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)))]),
          const SizedBox(height: 14),
          ...children,
        ]),
      );

  Widget _websiteSample(_OnboardingStep step) => _sampleCard(icon: step.icon, label: copy.pick('Your club website', 'Faqja e klubit'), children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: WelcomeStyle.lime, borderRadius: BorderRadius.circular(10)),
          child: Row(children: [const Icon(Icons.shield_outlined, color: WelcomeStyle.ink, size: 30), const SizedBox(width: 10), Expanded(child: Text(copy.pick('Club identity', 'Identiteti i klubit'), style: const TextStyle(color: WelcomeStyle.ink, fontWeight: FontWeight.w800)))]),
        ),
        const SizedBox(height: 11),
        Wrap(spacing: 9, runSpacing: 8, children: [for (final text in [copy.pick('Home', 'Ballina'), copy.pick('Teams', 'Ekipet'), copy.pick('News', 'Lajmet')]) Text(text, style: const TextStyle(color: Color(0xFFCFD9E1), fontSize: 12))]),
      ]);

  Widget _teamSample(_OnboardingStep step) => _sampleCard(icon: step.icon, label: copy.pick('Your club team', 'Ekipi i klubit'), children: [
        _sampleLine(Icons.shield_outlined, copy.pick('Club administrator', 'Administratori i klubit')),
        _sampleLine(Icons.sports_outlined, copy.pick('Coach', 'Trajneri')),
        _sampleLine(Icons.groups_outlined, copy.pick('Players & teams', 'Lojtarët dhe ekipet')),
      ]);

  Widget _calendarSample(_OnboardingStep step) => _sampleCard(icon: step.icon, label: copy.pick('Your season', 'Sezoni yt'), children: [
        _sampleLine(Icons.calendar_today_outlined, copy.pick('Training session', 'Seancë stërvitjeje')),
        _sampleLine(Icons.sports_soccer, copy.pick('Match day', 'Dita e ndeshjes')),
        _sampleLine(Icons.emoji_events_outlined, copy.pick('League table', 'Tabela e ligës')),
      ]);

  Widget _sampleLine(IconData icon, String label) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Container(padding: const EdgeInsets.all(7), decoration: BoxDecoration(color: const Color(0xFF244B40), borderRadius: BorderRadius.circular(9)), child: Icon(icon, color: WelcomeStyle.lime, size: 17)),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600))),
        ]),
      );
}

class _OnboardingStep {
  const _OnboardingStep({required this.icon, required this.heading, required this.description, required this.items});
  final IconData icon;
  final String heading;
  final String description;
  final List<String> items;
}
