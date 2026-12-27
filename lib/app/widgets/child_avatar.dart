import 'package:material_ui/material_ui.dart';

import '../../core/storage/profile_repository.dart';
import 'mascot_avatar.dart';

/// Displays the child's chosen [AvatarOption] in a rounded badge.
class ChildAvatar extends StatelessWidget {
  const ChildAvatar({
    super.key,
    required this.avatar,
    this.size = 68,
    this.selected = false,
  });

  final AvatarOption avatar;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(avatar.imageAsset == null ? 2 : size * 0.14),
      decoration: BoxDecoration(
        color: avatar.bgColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? const Color(0xFF1F9D8B) : Colors.white,
          width: selected ? 4 : 2.5,
        ),
      ),
      child: avatar.imageAsset == null
          ? MascotAvatar(size: size - 4)
          : Image.asset(
              avatar.imageAsset!,
              fit: BoxFit.contain,
              semanticLabel: avatar.labelAr,
            ),
    );
  }
}

