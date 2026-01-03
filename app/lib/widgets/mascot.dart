import 'package:flutter/material.dart';

enum MascotFace { neutral, happy, sad, surprised, teaching, teaching2 }

class MascotAvatar extends StatelessWidget {
  final MascotFace face;
  final double size;

  const MascotAvatar({super.key, required this.face, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: Image.asset(
        'assets/mascot/${face.name}.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
      ),
    );
  }
}
