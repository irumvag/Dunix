import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// The Duneix brand logo — usable anywhere at any size.
///
/// [size] controls the icon circle diameter.
/// [showText] toggles the "Duneix" wordmark below.
/// [showTagline] toggles the small tagline (only shown when [showText] is true).
/// [light] renders white text — useful on dark/primary backgrounds.
class AppLogo extends StatelessWidget {
  final double size;
  final bool showText;
  final bool showTagline;
  final bool light;

  const AppLogo({
    super.key,
    this.size = 72,
    this.showText = true,
    this.showTagline = false,
    this.light = false,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = light ? Colors.white : const Color(0xFF1A1A2E);
    final subColor =
        light ? Colors.white70 : const Color(0xFF1A1A2E).withValues(alpha: 0.5);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // ── Icon mark ────────────────────────────────────────────────────────
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFF6B35), Color(0xFFE63946)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF6B35).withValues(alpha: 0.35),
                blurRadius: size * 0.3,
                offset: Offset(0, size * 0.1),
              ),
            ],
          ),
          child: Center(
            child: _ForkKnife(size: size * 0.5),
          ),
        ),

        if (showText) ...[
          SizedBox(height: size * 0.18),
          // ── Wordmark ──────────────────────────────────────────────────────
          Text(
            'Duneix',
            style: TextStyle(fontFamily: 'serif',
              fontSize: size * 0.42,
              fontWeight: FontWeight.w700,
              color: textColor,
              letterSpacing: 1.2,
            ),
          ),
          if (showTagline) ...[
            SizedBox(height: size * 0.05),
            Text(
              'Fresh Meals, Your Way',
              style: GoogleFonts.lato(
                fontSize: size * 0.17,
                fontWeight: FontWeight.w400,
                color: subColor,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Custom painted fork & knife icon.
class _ForkKnife extends StatelessWidget {
  final double size;
  const _ForkKnife({required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _ForkKnifePainter(),
    );
  }
}

class _ForkKnifePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final w = size.width;
    final h = size.height;

    // ── Fork (left side) ─────────────────────────────────────────────────────
    // Handle
    canvas.drawLine(
      Offset(w * 0.28, h * 0.45),
      Offset(w * 0.28, h * 0.92),
      paint,
    );
    // Left tine
    canvas.drawLine(
      Offset(w * 0.18, h * 0.08),
      Offset(w * 0.18, h * 0.35),
      paint,
    );
    // Middle tine
    canvas.drawLine(
      Offset(w * 0.28, h * 0.08),
      Offset(w * 0.28, h * 0.45),
      paint,
    );
    // Right tine
    canvas.drawLine(
      Offset(w * 0.38, h * 0.08),
      Offset(w * 0.38, h * 0.35),
      paint,
    );
    // Base curve connecting tines to handle
    final forkPath = Path()
      ..moveTo(w * 0.18, h * 0.35)
      ..quadraticBezierTo(w * 0.18, h * 0.45, w * 0.28, h * 0.45)
      ..quadraticBezierTo(w * 0.38, h * 0.45, w * 0.38, h * 0.35);
    canvas.drawPath(forkPath, paint);

    // ── Knife (right side) ───────────────────────────────────────────────────
    // Handle + blade as one line
    canvas.drawLine(
      Offset(w * 0.72, h * 0.08),
      Offset(w * 0.72, h * 0.92),
      paint,
    );
    // Blade curve (right side)
    final bladePath = Path()
      ..moveTo(w * 0.72, h * 0.08)
      ..quadraticBezierTo(w * 0.88, h * 0.2, w * 0.72, h * 0.42);
    canvas.drawPath(bladePath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
