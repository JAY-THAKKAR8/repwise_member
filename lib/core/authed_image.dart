import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../staff_api_client.dart';

/// Displays an image served by apps/api/src/lib/files.ts's GET /files/:id —
/// that route requires auth, so plain Image.network (no bearer header) can't
/// load it; this fetches the bytes via StaffApiClient's authenticated client
/// instead and renders them with Image.memory.
class AuthedImage extends StatefulWidget {
  final String url; // as the backend returns it, e.g. "/api/files/<id>"
  final double? width;
  final double? height;
  final BoxFit fit;
  const AuthedImage({super.key, required this.url, this.width, this.height, this.fit = BoxFit.cover});

  @override
  State<AuthedImage> createState() => _AuthedImageState();
}

class _AuthedImageState extends State<AuthedImage> {
  late Future<Uint8List> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(AuthedImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _future = _load();
  }

  Future<Uint8List> _load() async {
    // StaffApiClient's Dio base URL already includes "/api" — strip it from
    // the backend-returned path so the two don't get concatenated twice.
    final path = widget.url.startsWith('/api/') ? widget.url.substring(4) : widget.url;
    final bytes = await StaffApiClient.instance.getBytes(path);
    return Uint8List.fromList(bytes);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasData) return Image.memory(snap.data!, width: widget.width, height: widget.height, fit: widget.fit, gaplessPlayback: true);
        if (snap.hasError) {
          return Container(width: widget.width, height: widget.height, color: Colors.black12, child: const Icon(Icons.broken_image_outlined));
        }
        return SizedBox(
          width: widget.width,
          height: widget.height,
          child: const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
        );
      },
    );
  }
}
