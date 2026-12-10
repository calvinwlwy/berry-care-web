import 'package:flutter/material.dart';

import '../../helper/constant.dart';
import '../../helper/session.dart';
import '../../widget/app_widgets.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({required this.onLogout, super.key});

  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    final user = Session.current;
    final name = user?.name ?? '';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        pagePadding,
        space16,
        pagePadding,
        space24,
      ),
      children: [
        const ScreenHeader(title: 'Profil Operator', eyebrow: 'AKUN LAPANGAN'),
        AppCard(
          padding: const EdgeInsets.all(space16),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: lightGreen,
                  borderRadius: BorderRadius.circular(cardRadius),
                ),
                child: Text(
                  initials.isEmpty ? 'U' : initials,
                  style: const TextStyle(
                    color: darkGreen,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: space4),
                    Text(
                      user?.email ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: mutedColor, fontSize: 11),
                    ),
                    const SizedBox(height: space8),
                    AppBadge(label: (user?.role ?? '').toUpperCase()),
                  ],
                ),
              ),
              const SizedBox(width: space8),
              Text(
                'ID ${user?.id ?? '-'}',
                style: const TextStyle(
                  color: mutedColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: space24),
        AppButton(
          label: 'Keluar',
          danger: true,
          onPressed: onLogout,
          centerLabel: true,
        ),
      ],
    );
  }
}
