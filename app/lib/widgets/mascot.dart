import 'package:flutter/material.dart';

enum MascotFace { neutral, happy, sad, surprised, teaching, teaching2 }

class TutorPanel extends StatelessWidget {
  final MascotFace? face;
  final double mascotSize;
  final Widget status;
  final Widget notes;

  const TutorPanel({
    super.key,
    required this.face,
    required this.status,
    required this.notes,
    this.mascotSize = 96,
  });

  @override
  Widget build(BuildContext context) {
    final face = this.face;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          // the card may be stretched to fill the screen, the text stays up
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (face != null) ...[
              MascotAvatar(face: face, size: mascotSize),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [status, notes],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MascotAvatar extends StatelessWidget {
  final MascotFace face;
  final double size;

  const MascotAvatar({super.key, required this.face, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/mascot/${face.name}.webp',
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }
}
