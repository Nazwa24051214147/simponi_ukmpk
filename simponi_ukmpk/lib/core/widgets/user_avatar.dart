import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../data/services/profile_photo_service.dart';

/// Komponen foto profil bersama untuk seluruh halaman SIMPONI.
///
/// Jika [isCurrentUser] bernilai true, widget memantau [ProfilePhotoService.photoBytes]
/// secara reaktif. Jika bukan pengguna login, widget memuat foto dari Laravel Storage
/// berdasarkan [profilePhotoPath] dan [userId]. Apabila foto belum tersedia atau gagal
/// dimuat, widget menampilkan avatar default (`assets/images/profile_default.png`).
class UserAvatar extends StatefulWidget {
  final double size;
  final bool isCurrentUser;
  final int? userId;
  final String? profilePhotoPath;
  final double padding;
  final Color backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final List<BoxShadow>? boxShadow;

  const UserAvatar({
    super.key,
    this.size = 44,
    this.isCurrentUser = false,
    this.userId,
    this.profilePhotoPath,
    this.padding = 0,
    this.backgroundColor = Colors.white,
    this.borderColor,
    this.borderWidth = 0,
    this.boxShadow,
  });

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  Future<Uint8List?>? _photoFuture;

  @override
  void initState() {
    super.initState();
    _initPhotoFuture();
  }

  @override
  void didUpdateWidget(covariant UserAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isCurrentUser != widget.isCurrentUser ||
        oldWidget.userId != widget.userId ||
        oldWidget.profilePhotoPath != widget.profilePhotoPath) {
      _initPhotoFuture();
    }
  }

  void _initPhotoFuture() {
    final hasPath = widget.profilePhotoPath != null &&
        widget.profilePhotoPath!.trim().isNotEmpty;
    if (!widget.isCurrentUser && hasPath) {
      _photoFuture = ProfilePhotoService.fetchUserPhotoBytes(
        userId: widget.userId,
        profilePhotoPath: widget.profilePhotoPath,
      );
    } else {
      _photoFuture = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final innerSize = (widget.size - (widget.padding * 2)).clamp(1.0, widget.size);

    return Container(
      width: widget.size,
      height: widget.size,
      padding: EdgeInsets.all(widget.padding),
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        shape: BoxShape.circle,
        border: widget.borderColor != null && widget.borderWidth > 0
            ? Border.all(
                color: widget.borderColor!,
                width: widget.borderWidth,
              )
            : null,
        boxShadow: widget.boxShadow,
      ),
      child: ClipOval(
        child: widget.isCurrentUser
            ? ValueListenableBuilder<Uint8List?>(
                valueListenable: ProfilePhotoService.photoBytes,
                builder: (context, bytes, _) {
                  return _buildImageFromBytes(bytes, innerSize);
                },
              )
            : (_photoFuture != null
                ? FutureBuilder<Uint8List?>(
                    future: _photoFuture,
                    builder: (context, snapshot) {
                      return _buildImageFromBytes(snapshot.data, innerSize);
                    },
                  )
                : _buildDefaultAvatar(innerSize)),
      ),
    );
  }

  Widget _buildImageFromBytes(Uint8List? bytes, double innerSize) {
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: innerSize,
        height: innerSize,
        errorBuilder: (_, _, _) => _buildDefaultAvatar(innerSize),
      );
    }

    return _buildDefaultAvatar(innerSize);
  }

  Widget _buildDefaultAvatar(double innerSize) {
    return Image.asset(
      ProfilePhotoService.defaultPhotoAsset,
      fit: BoxFit.cover,
      width: innerSize,
      height: innerSize,
      errorBuilder: (_, _, _) {
        return Container(
          width: innerSize,
          height: innerSize,
          color: AppTheme.teal.withValues(alpha: 0.12),
          alignment: Alignment.center,
          child: Icon(
            Icons.person,
            color: AppTheme.teal,
            size: innerSize * 0.5,
          ),
        );
      },
    );
  }
}
