import 'package:material_ui/material_ui.dart';

import '../screens/profile_screen.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';

class ProfileAvatarButton extends StatelessWidget {
  const ProfileAvatarButton({super.key});

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final profile = store.profile;
    final c = context.folio;

    return Semantics(
      button: true,
      label: 'Profile and settings',
      child: Tooltip(
        message: 'Profile',
        child: InkWell(
          borderRadius: BorderRadius.circular(FolioRadius.control),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ProfileScreen()),
          ),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Color(profile.avatarHex),
                  shape: BoxShape.circle,
                  border: Border.all(color: c.divider, width: 1),
                ),
                alignment: Alignment.center,
                child: Text(
                  profile.initials,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
