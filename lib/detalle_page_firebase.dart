// lib/detalle_page_firebase.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'new_post_screen.dart';
import 'post_card.dart';
import 'services/firebase_post_repository.dart';

class DetallePage extends StatefulWidget {
  const DetallePage({super.key});

  @override
  State<DetallePage> createState() => _DetallePageState();
}

class _DetallePageState extends State<DetallePage> {
  final _repo = FirebasePostRepository();

  Future<void> _like(String postId) async {
    await _repo.likePost(postId);
  }

  Future<void> _goToNewPost() async {
    // Usuario "quemado" para pruebas
    const userId = '8fQg1SVm3mBJ1cWdp2tZ';
    const userName = 'Juan Pablo';
    const userAvatar =
        'https://png.pngtree.com/png-vector/20231019/ourmid/pngtree-user-profile-avatar-png-image_10211467.png';

    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const NewPostScreen(
          userId: userId,
          userName: userName,
          userAvatar: userAvatar,
        ),
      ),
    );

    if (created == true) {
      // El StreamBuilder ya se actualizará solo
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Feed (Firebase)')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _repo.streamPosts(limit: 50),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No hay publicaciones todavía'));
          }

          final docs = snapshot.data!.docs;

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 0),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final d = doc.data();

              final id = doc.id;
              final user = (d['user'] ?? 'Usuario') as String;
              final description = (d['description'] ?? '') as String;

              // NUEVO: leemos base64 (prioridad) y también url por compatibilidad
              final imageBase64 = (d['imageBase64'] ?? '') as String;
              final imageUrl = (d['imageUrl'] ?? '') as String;

              // NUEVO: avatar opcional
              final userAvatar = (d['userAvatar'] ?? '') as String;

              // createdAt puede venir null si aún no resolvió el serverTimestamp
              final createdAt = (d['createdAt'] as Timestamp?)
                  ?.toDate(); // DateTime? ahora

              final likes = (d['likes'] ?? 0) as int;

              return PostCard(
                user: user,
                description: description,
                imageBase64: imageBase64.isNotEmpty ? imageBase64 : null,
                imageUrl: imageUrl.isNotEmpty ? imageUrl : null,
                userAvatar: userAvatar.isNotEmpty ? userAvatar : null,
                createdAt: createdAt, // puede ser null; PostCard lo maneja
                likes: likes,
                onLike: () => _like(id),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _goToNewPost,
        child: const Icon(Icons.add),
      ),
    );
  }
}
