import 'package:flutter/material.dart';

abstract final class WelcomeStyle {
  static const ink = Color(0xFF101D2A);
  static const navy = Color(0xFF0B1926);
  static const panel = Color(0xFF132638);
  static const lime = Color(0xFFC5F368);
  static const pale = Color(0xFFF5F7F2);
  static const muted = Color(0xFF5C6A72);
  static const line = Color(0xFFE1E7DF);
  static const white = Colors.white;

  static TextStyle title(double size, {Color color = ink}) => TextStyle(
        color: color,
        fontSize: size,
        height: 1.08,
        fontWeight: FontWeight.w800,
        letterSpacing: -size * .035,
      );

  static TextStyle paragraph({Color color = muted, double size = 16}) =>
      TextStyle(color: color, fontSize: size, height: 1.55);

  static ButtonStyle primary({bool dark = false}) => FilledButton.styleFrom(
        backgroundColor: dark ? lime : ink,
        foregroundColor: dark ? ink : white,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
        minimumSize: const Size(0, 52),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );

  static ButtonStyle secondary({bool dark = false}) => OutlinedButton.styleFrom(
        foregroundColor: dark ? white : ink,
        side: BorderSide(color: dark ? const Color(0xFF546272) : line),
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );
}

/// The selected Club Shield brand mark; shared across public and admin surfaces.
class ClubOsMark extends StatelessWidget {
  const ClubOsMark({this.size = 36, this.onDark = false, super.key});
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(onDark ? size * .09 : 0),
        decoration: BoxDecoration(
          color: onDark ? WelcomeStyle.pale : Colors.transparent,
          borderRadius: BorderRadius.circular(size * .23),
        ),
        child: Image.asset(
          'assets/images/clubos_shield.png',
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          errorBuilder: (_, error, stack) => Icon(
            Icons.shield_outlined,
            size: size * .75,
            color: WelcomeStyle.ink,
          ),
        ),
      );
}

class ClubOsWordmark extends StatelessWidget {
  const ClubOsWordmark({this.light = false, super.key});
  final bool light;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClubOsMark(onDark: light),
          const SizedBox(width: 9),
          Text(
            'ClubOS',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.1,
              color: light ? Colors.white : WelcomeStyle.ink,
            ),
          ),
        ],
      );
}

class WelcomeCopy {
  const WelcomeCopy(this.locale);
  final String locale;
  bool get sq => locale == 'sq';
  String pick(String en, String al) => sq ? al : en;
  String route(String path) => sq ? '$path?lang=sq' : path;
}

class SportPhoto extends StatelessWidget {
  const SportPhoto({super.key});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/club_training.jpg',
        fit: BoxFit.cover,
        alignment: Alignment.centerRight,
        errorBuilder: (_, error, stack) => const ColoredBox(
          color: WelcomeStyle.panel,
          child: Center(
            child: Icon(Icons.sports_soccer, size: 88, color: WelcomeStyle.lime),
          ),
        ),
      );
}

class ModuleTile extends StatelessWidget {
  const ModuleTile({required this.icon, required this.title, required this.body, super.key});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: WelcomeStyle.line),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: WelcomeStyle.pale,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: WelcomeStyle.ink, size: 25),
            ),
            const SizedBox(height: 19),
            Text(title, style: const TextStyle(color: WelcomeStyle.ink, fontSize: 19, fontWeight: FontWeight.w700)),
            const SizedBox(height: 9),
            Text(body, style: WelcomeStyle.paragraph(size: 15)),
          ],
        ),
      );
}
