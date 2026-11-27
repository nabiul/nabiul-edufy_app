import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/app_user.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({required this.user, this.radius = 28, super.key});

  final AppUser user;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final imageUrl = profileImageUrl(user.image);
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: Text(
        user.fullName.isEmpty ? '?' : user.fullName[0].toUpperCase(),
        style: TextStyle(
          color: Theme.of(context).colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w800,
          fontSize: radius * .7,
        ),
      ),
    );
    if (imageUrl == null) return fallback;
    return ClipOval(
      child: SizedBox(
        width: radius * 2,
        height: radius * 2,
        child: Image.network(
          imageUrl,
          fit: BoxFit.cover,
          errorBuilder: (_, error, stackTrace) => fallback,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : fallback,
        ),
      ),
    );
  }
}

String? profileImageUrl(String? image) {
  final path = image?.trim();
  if (path == null || path.isEmpty || path == 'default.jpg') return null;
  if (path.startsWith('data:') ||
      path.startsWith('http://') ||
      path.startsWith('https://')) {
    return path;
  }
  final base = ApiConfig.baseUrl.replaceFirst(RegExp(r'/api/v1$'), '');
  final normalized = path.startsWith('/') ? path.substring(1) : path;
  return normalized.startsWith('storage/')
      ? '$base/$normalized'
      : '$base/storage/$normalized';
}
