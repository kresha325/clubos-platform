import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'welcome_theme.dart';

class LandingScreen extends StatefulWidget {
  const LandingScreen({this.locale = 'en', super.key});
  final String locale;

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final _featuresKey = GlobalKey();
  final _stepsKey = GlobalKey();
  WelcomeCopy get copy => WelcomeCopy(widget.locale);
  void _getStarted() => context.go(copy.route('/onboarding'));
  void _signIn() => context.go('/sign-in');
  void _scrollTo(GlobalKey key) {
    final target = key.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: WelcomeStyle.pale,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 920;
              final pagePadding = constraints.maxWidth < 600 ? 20.0 : 36.0;
              return SingleChildScrollView(
                key: const Key('landing-scroll'),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1280),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: pagePadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _header(wide),
                          const SizedBox(height: 18),
                          _hero(wide),
                          const SizedBox(height: 24),
                          _strip(),
                          SizedBox(height: wide ? 84 : 54),
                          _features(),
                          SizedBox(height: wide ? 84 : 54),
                          _howItWorks(),
                          SizedBox(height: wide ? 84 : 54),
                          _bottomCta(),
                          _footer(),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );

  Widget _header(bool wide) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            const ClubOsWordmark(),
            const Spacer(),
            if (wide) ...[
              TextButton(style: TextButton.styleFrom(foregroundColor: WelcomeStyle.ink), onPressed: () => _scrollTo(_featuresKey), child: Text(copy.pick('Features', 'Funksionet'))),
              const SizedBox(width: 9),
              TextButton(style: TextButton.styleFrom(foregroundColor: WelcomeStyle.ink), onPressed: () => _scrollTo(_stepsKey), child: Text(copy.pick('How it works', 'Si funksionon'))),
              const SizedBox(width: 22),
            ],
            PopupMenuButton<String>(
              tooltip: copy.pick('Language', 'Gjuha'),
              initialValue: widget.locale,
              onSelected: (lang) => context.replace(lang == 'sq' ? '/?lang=sq' : '/'),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'en', child: Text('English')),
                PopupMenuItem(value: 'sq', child: Text('Shqip')),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.language, size: 19, color: WelcomeStyle.ink),
                  const SizedBox(width: 5),
                  Text(copy.sq ? 'SQ' : 'EN', style: const TextStyle(color: WelcomeStyle.ink, fontWeight: FontWeight.w700, fontSize: 13)),
                ]),
              ),
            ),
            TextButton(style: TextButton.styleFrom(foregroundColor: WelcomeStyle.ink), onPressed: _signIn, child: Text(copy.pick('Sign in', 'Hyr'))),
            if (wide) ...[
              const SizedBox(width: 12),
              FilledButton(style: WelcomeStyle.primary(), onPressed: _getStarted, child: Text(copy.pick('Get started', 'Fillo tani'))),
            ],
          ],
        ),
      );

  Widget _hero(bool wide) => Container(
        decoration: BoxDecoration(color: WelcomeStyle.navy, borderRadius: BorderRadius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: wide
            ? Row(children: [
                Expanded(flex: 10, child: Padding(padding: const EdgeInsets.fromLTRB(44, 58, 24, 58), child: _heroCopy(true))),
                Expanded(flex: 11, child: SizedBox(height: 530, child: _heroVisual())),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: const EdgeInsets.fromLTRB(24, 35, 24, 28), child: _heroCopy(false)),
                SizedBox(height: 330, child: _heroVisual()),
              ]),
      );

  Widget _heroCopy(bool wide) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(copy.pick('BUILT FOR SPORTS CLUBS', 'NDËRTUAR PËR KLUBE SPORTIVE'), style: const TextStyle(color: WelcomeStyle.lime, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5)),
          const SizedBox(height: 18),
          Text(copy.pick('Your club.\nOne platform.', 'Klubi yt.\nNjë platformë.'), style: WelcomeStyle.title(wide ? 64 : 42, color: Colors.white)),
          const SizedBox(height: 20),
          Text(copy.pick('Build your club website, organize teams and manage the season — all from one digital workspace.', 'Krijo faqen e klubit, organizo ekipet dhe menaxho sezonin — nga një hapësirë digjitale.'), style: WelcomeStyle.paragraph(color: const Color(0xFFC5D2DA), size: 17)),
          const SizedBox(height: 30),
          Wrap(spacing: 12, runSpacing: 12, children: [
            FilledButton.icon(style: WelcomeStyle.primary(dark: true), onPressed: _getStarted, icon: const Icon(Icons.arrow_forward_rounded, size: 19), label: Text(copy.pick('Start building', 'Fillo ndërtimin'))),
            OutlinedButton(style: WelcomeStyle.secondary(dark: true), onPressed: () => _scrollTo(_featuresKey), child: Text(copy.pick('Explore features', 'Shiko funksionet'))),
          ]),
          const SizedBox(height: 18),
          Text(copy.pick('For administrators, coaches and club teams.', 'Për administratorë, trajnerë dhe ekipe klubesh.'), style: const TextStyle(color: Color(0xFFA0B4C2), fontSize: 13)),
        ],
      );

  Widget _heroVisual() => Stack(
        fit: StackFit.expand,
        children: [
          const SportPhoto(),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0x55101D2A), Color(0xE60B1926)]))),
          Positioned(bottom: 20, left: 20, right: 20, child: _workspacePreview()),
        ],
      );

  Widget _workspacePreview() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xF3152939),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: const Color(0xFF536778)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.shield_outlined, color: WelcomeStyle.lime, size: 22),
            const SizedBox(width: 9),
            Expanded(child: Text(copy.pick('Club workspace', 'Hapësira e klubit'), style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
            Text(copy.pick('Preview', 'Shembull'), style: const TextStyle(color: Color(0xFFA7BBC8), fontSize: 12)),
          ]),
          const SizedBox(height: 14),
          _previewRow(Icons.web_outlined, copy.pick('Club website', 'Faqja e klubit'), copy.pick('Public presence', 'Prezenca publike')),
          const Divider(color: Color(0x334C6576), height: 15),
          _previewRow(Icons.groups_outlined, copy.pick('Teams & players', 'Ekipet dhe lojtarët'), copy.pick('Organize your roster', 'Organizo lojtarët')),
          const Divider(color: Color(0x334C6576), height: 15),
          _previewRow(Icons.calendar_month_outlined, copy.pick('Season calendar', 'Kalendari i sezonit'), copy.pick('Matches & training', 'Ndeshje dhe stërvitje')),
        ]),
      );

  Widget _previewRow(IconData icon, String title, String subtitle) => Row(children: [
        Icon(icon, color: WelcomeStyle.lime, size: 21),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
          Text(subtitle, style: const TextStyle(color: Color(0xFFB6C7CF), fontSize: 12)),
        ])),
        const Icon(Icons.chevron_right, color: Color(0xFF9EB0BD), size: 18),
      ]);

  Widget _strip() => Wrap(
        alignment: WrapAlignment.center,
        spacing: 28,
        runSpacing: 12,
        children: [
          _benefit(Icons.devices_outlined, copy.pick('Web & mobile', 'Web dhe mobile')),
          _benefit(Icons.manage_accounts_outlined, copy.pick('Role-based workspaces', 'Hapësira sipas roleve')),
          _benefit(Icons.public_outlined, copy.pick('Public club websites', 'Faqe publike të klubeve')),
        ],
      );

  Widget _benefit(IconData icon, String text) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, color: WelcomeStyle.muted, size: 20), const SizedBox(width: 8), Text(text, style: const TextStyle(color: WelcomeStyle.muted, fontWeight: FontWeight.w600, fontSize: 13))]);

  Widget _features() => Column(
        key: _featuresKey,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(copy.pick('Everything your club needs', 'Gjithçka që i duhet klubit'), style: WelcomeStyle.title(36)),
          const SizedBox(height: 10),
          Text(copy.pick('Connect the public face of your club with the work happening behind the scenes.', 'Lidh prezencën publike të klubit me punën e përditshme të ekipit.'), style: WelcomeStyle.paragraph()),
          const SizedBox(height: 24),
          LayoutBuilder(builder: (context, constraints) {
            final count = constraints.maxWidth >= 860 ? 3 : constraints.maxWidth >= 560 ? 2 : 1;
            final width = (constraints.maxWidth - (count - 1) * 14) / count;
            final modules = <(IconData, String, String)>[
              (Icons.web_outlined, copy.pick('Website builder', 'Krijuesi i faqes'), copy.pick('Publish your club identity, information and content on a dedicated public website.', 'Publiko identitetin, informacionin dhe përmbajtjen e klubit në faqen publike.')),
              (Icons.groups_outlined, copy.pick('Teams & players', 'Ekipet dhe lojtarët'), copy.pick('Organize age categories, team rosters and player profiles from your workspace.', 'Organizo kategoritë e moshave, listat e ekipeve dhe profilet e lojtarëve.')),
              (Icons.calendar_month_outlined, copy.pick('Training & attendance', 'Stërvitjet dhe prezenca'), copy.pick('Plan sessions, assign coaches and keep track of training attendance.', 'Planifiko seancat, cakto trajnerët dhe regjistro prezencën.')),
              (Icons.sports_score_outlined, copy.pick('Matches & results', 'Ndeshjet dhe rezultatet'), copy.pick('Schedule fixtures and record official scores and individual performance.', 'Planifiko ndeshjet dhe regjistro rezultatet e performancën individuale.')),
              (Icons.emoji_events_outlined, copy.pick('Leagues & seasons', 'Ligat dhe sezonet'), copy.pick('Manage league fixtures, seasons and standings across participating teams.', 'Menaxho ndeshjet, sezonet dhe tabelat e ekipeve pjesëmarrëse.')),
              (Icons.admin_panel_settings_outlined, copy.pick('Members & roles', 'Anëtarët dhe rolet'), copy.pick('Invite club staff and organize their responsibilities in one workspace.', 'Fto stafin e klubit dhe organizo përgjegjësitë në një hapësirë.')),
            ];
            return Wrap(spacing: 14, runSpacing: 14, children: modules.map((m) => SizedBox(width: width, child: ModuleTile(icon: m.$1, title: m.$2, body: m.$3))).toList());
          }),
        ],
      );

  Widget _howItWorks() => Column(
        key: _stepsKey,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(copy.pick('From your first club to match day', 'Nga klubi i parë deri te dita e ndeshjes'), style: WelcomeStyle.title(36)),
          const SizedBox(height: 24),
          LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            final width = wide ? (constraints.maxWidth - 32) / 3 : constraints.maxWidth;
            final items = [
              (Icons.person_add_alt_1_outlined, copy.pick('Create your account', 'Krijo llogarinë'), copy.pick('Register and verify your email to access your workspace.', 'Regjistrohu dhe verifiko emailin për të hyrë në hapësirën tënde.')),
              (Icons.shield_outlined, copy.pick('Set up your club', 'Konfiguro klubin'), copy.pick('Choose a club name and website address, then add your staff and teams.', 'Zgjidh emrin dhe adresën e klubit, pastaj shto stafin dhe ekipet.')),
              (Icons.rocket_launch_outlined, copy.pick('Publish and manage', 'Publiko dhe menaxho'), copy.pick('Prepare your public website and manage the season from your dashboard.', 'Përgatit faqen publike dhe menaxho sezonin nga paneli.')),
            ];
            return Wrap(spacing: 16, runSpacing: 20, children: items.map((item) => SizedBox(width: width, child: ModuleTile(icon: item.$1, title: item.$2, body: item.$3))).toList());
          }),
        ],
      );

  Widget _bottomCta() => Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(color: WelcomeStyle.lime, borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(copy.pick('Give your club a digital home.', 'Jepi klubit një shtëpi digjitale.'), style: WelcomeStyle.title(38)),
          const SizedBox(height: 12),
          Text(copy.pick('Start with an account and build your club workspace.', 'Fillo me një llogari dhe ndërto hapësirën e klubit.'), style: WelcomeStyle.paragraph(color: WelcomeStyle.ink)),
          const SizedBox(height: 22),
          FilledButton.icon(style: WelcomeStyle.primary(), onPressed: _getStarted, icon: const Icon(Icons.arrow_forward), label: Text(copy.pick('Get started', 'Fillo tani'))),
        ]),
      );

  Widget _footer() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, runSpacing: 16, children: [
          const ClubOsWordmark(),
          Text(copy.pick('ClubOS · A Binisoft platform', 'ClubOS · Platformë e Binisoft'), style: const TextStyle(color: WelcomeStyle.muted, fontSize: 13)),
          TextButton(style: TextButton.styleFrom(foregroundColor: WelcomeStyle.ink), onPressed: _signIn, child: Text(copy.pick('Sign in', 'Hyr'))),
        ]),
      );
}
