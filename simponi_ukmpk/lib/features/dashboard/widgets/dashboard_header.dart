
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/user_model.dart';
import '../../../data/services/profile_photo_service.dart';

class DashboardHeader extends StatelessWidget {
  final UserModel? user;
  final String roleBadgeText;
  final Color roleBadgeColor;
  final VoidCallback? onProfileTap;

  const DashboardHeader({
    super.key,
    required this.user,
    required this.roleBadgeText,
    required this.roleBadgeColor,
    this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = user?.name.isNotEmpty == true
        ? user!.name
        : 'Pengguna';

    final email = user?.email ?? '-';
    final member = user?.member;

    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth >= 600;

    final hour = DateTime.now().hour;
    final greeting = hour < 11
        ? 'Pagi'
        : hour < 15
            ? 'Siang'
            : hour < 18
                ? 'Sore'
                : 'Malam';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF123C50),
            Color(0xFF176B78),
            Color(0xFF218B8A),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: AppTheme.deepNavy.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned(
              right: -55,
              top: -75,
              child: Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Positioned(
              right: -35,
              bottom: -100,
              child: Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(isTablet ? 26 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Selamat $greeting',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.82),
                                fontSize: isTablet ? 18 : 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: isTablet ? 25 : 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 9),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Colors.white,
                                    Color(0xFFDDF4F0),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                roleBadgeText,
                                style: const TextStyle(
                                  color: Color(0xFF155768),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: onProfileTap,
                        child: Stack(
                          children: [
                            ValueListenableBuilder<Uint8List?>(
                              valueListenable:
                                  ProfilePhotoService.photoBytes,
                              builder: (context, bytes, child) {
                                return Container(
                                  width: isTablet ? 150 : 100,
                                  height: isTablet ? 150 : 100,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white70,
                                      width: 2,
                                    ),
                                  ),
                                  child: ClipOval(
                                    child: Image(
                                      image: ProfilePhotoService.getImageProvider(
                                        fallbackAsset: roleBadgeText.toUpperCase().contains('ADMIN')
                                            ? 'assets/images/profil_nazwa.png'
                                            : 'assets/images/profil_fitria.png',
                                      ),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) {
                                        return const Icon(
                                          Icons.person,
                                          color: AppTheme.teal,
                                          size: 42,
                                        );
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.camera_alt,
                                  color: AppTheme.teal,
                                  size: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: isTablet ? 15 : 12,
                    ),
                  ),
                  if (member != null) ...[
                    const SizedBox(height: 7),
                    Text(
                      'NIM: ${member.nim}',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: isTablet ? 14 : 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      '${member.divisionName} • ${member.position}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: isTablet ? 13 : 11,
                      ),
                    ),
                  ],
                  const SizedBox(height: 15),
                  Container(
                    height: 1,
                    color: Colors.white.withValues(alpha: 0.28),
                  ),
                  const SizedBox(height: 11),
                  Wrap(
                    spacing: 4,
                    runSpacing: 3,
                    children: [
                      Text(
                        AppConstants.appTagline,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: isTablet ? 13 : 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        AppConstants.appMotto,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isTablet ? 13 : 10,
                          fontWeight: FontWeight.w700,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
