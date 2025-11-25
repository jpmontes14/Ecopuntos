// lib/post_card.dart
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';

class PostCard extends StatelessWidget {
  final String user;
  final String description;

  /// Imagen del post:
  /// - Si viene `imageBase64`, se usará primero
  /// - Si no, se intenta `imageUrl`
  final String? imageBase64;
  final String? imageUrl;

  /// Avatar (opcional): URL de imagen del usuario
  final String? userAvatar;

  /// Fecha (puede ser nula si Firestore aún no resolvió el serverTimestamp)
  final DateTime? createdAt;

  final int likes;
  final VoidCallback? onLike;

  const PostCard({
    super.key,
    required this.user,
    required this.description,
    this.imageBase64,
    this.imageUrl,
    this.userAvatar,
    this.createdAt,
    this.likes = 0,
    this.onLike,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bytes = _bytesFromBase64(imageBase64);

    return Card(
      margin: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      elevation: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header con avatar y nombre
          ListTile(
            leading: _buildAvatar(),
            title: Text(
              user,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(_timeAgo(createdAt), maxLines: 1),
          ),

          // Imagen del post (base64 > url > placeholder)
          if (bytes != null || (imageUrl != null && imageUrl!.isNotEmpty))
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: double.infinity,
                height: 250,
                child: (bytes != null)
                    ? Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (_, __, ___) => _imageFallback(),
                      )
                    : Image.network(
                        imageUrl!,
                        fit: BoxFit.cover,
                        loadingBuilder: (c, w, progress) =>
                            progress == null ? w : _imageLoading(),
                        errorBuilder: (_, __, ___) => _imageFallback(),
                      ),
              ),
            ),

          // Descripción
          if (description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(description, style: theme.textTheme.bodyMedium),
            ),

          // Acciones
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.favorite_border),
                  onPressed: onLike,
                  tooltip: 'Me gusta',
                ),
                Text('$likes'),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.comment_outlined),
                  onPressed: () {}, // hook para comentarios futuros
                  tooltip: 'Comentar',
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  /// Avatar: usa `userAvatar` si viene, si no inicial del nombre.
  Widget _buildAvatar() {
    final avatar = userAvatar ?? '';
    if (avatar.isNotEmpty) {
      return CircleAvatar(backgroundImage: NetworkImage(avatar));
    }
    final initial = user.isNotEmpty ? user.characters.first.toUpperCase() : '?';
    return CircleAvatar(child: Text(initial));
  }

  /// Convierte base64 a bytes (seguro). Devuelve null si no es válido o viene vacío.
  Uint8List? _bytesFromBase64(String? b64) {
    if (b64 == null || b64.isEmpty) return null;
    try {
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  /// Texto "hace X" tolerante a `null`.
  String _timeAgo(DateTime? dt) {
    if (dt == null) return 'justo ahora';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 45) return 'justo ahora';
    if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Hace ${diff.inHours} h';
    return 'Hace ${diff.inDays} d';
  }

  Widget _imageLoading() => const Center(
    child: Padding(
      padding: EdgeInsets.all(16),
      child: CircularProgressIndicator(strokeWidth: 2),
    ),
  );

  Widget _imageFallback() => const Center(
    child: Icon(Icons.broken_image_outlined, size: 40, color: Colors.grey),
  );
}
