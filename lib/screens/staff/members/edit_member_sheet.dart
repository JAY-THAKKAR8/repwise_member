import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import '../../../core/authed_image.dart';
import '../../../theme.dart';
import 'edit_member_cubit.dart';
import 'edit_member_repository.dart';

/// Edit profile fields + WhatsApp opt-in + photo (PATCH /members/:id) —
/// mirrors apps/web/src/app/(app)/members/[id]/dialogs.tsx's EditSheet.
class EditMemberSheet extends StatelessWidget {
  final Map<String, dynamic> member;
  final EditMemberRepository repository;
  const EditMemberSheet({super.key, required this.member, this.repository = const EditMemberRepository()});

  @override
  Widget build(BuildContext context) {
    final initialPhoto = member['photo']?.toString() ?? '';
    return BlocProvider(
      create: (_) => EditMemberCubit(repository, member['_id'].toString(), initialWhatsapp: (member['consent'] as Map?)?['whatsapp'] == true, initialPhoto: initialPhoto),
      child: _EditMemberView(member: member, initialPhoto: initialPhoto),
    );
  }
}

class _EditMemberView extends StatefulWidget {
  final Map<String, dynamic> member;
  final String initialPhoto;
  const _EditMemberView({required this.member, required this.initialPhoto});
  @override
  State<_EditMemberView> createState() => _EditMemberViewState();
}

// Only manages TextEditingController lifecycle — never calls setState.
class _EditMemberViewState extends State<_EditMemberView> {
  late final _nameCtrl = TextEditingController(text: widget.member['name']?.toString() ?? '');
  late final _phoneCtrl = TextEditingController(text: widget.member['phone']?.toString() ?? '');
  late final _emailCtrl = TextEditingController(text: widget.member['email']?.toString() ?? '');
  late final _addressCtrl = TextEditingController(text: widget.member['address']?.toString() ?? '');
  bool _resizingPhoto = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(BuildContext context) async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (picked == null) return;
    setState(() => _resizingPhoto = true);
    try {
      final bytes = await picked.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return;
      final side = decoded.width < decoded.height ? decoded.width : decoded.height;
      final cropped = img.copyCrop(decoded, x: (decoded.width - side) ~/ 2, y: (decoded.height - side) ~/ 2, width: side, height: side);
      final resized = img.copyResize(cropped, width: 320, height: 320);
      final jpgBytes = img.encodeJpg(resized, quality: 82);
      if (context.mounted) context.read<EditMemberCubit>().setPhoto('data:image/jpeg;base64,${base64Encode(jpgBytes)}');
    } finally {
      if (mounted) setState(() => _resizingPhoto = false);
    }
  }

  Future<void> _save(BuildContext context) async {
    final cubit = context.read<EditMemberCubit>();
    await cubit.save(name: _nameCtrl.text, phone: _phoneCtrl.text, email: _emailCtrl.text, address: _addressCtrl.text, initialPhoto: widget.initialPhoto);
    if (mounted && cubit.state.done) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return BlocBuilder<EditMemberCubit, EditMemberState>(
      builder: (context, state) {
        final cubit = context.read<EditMemberCubit>();
        final photoIsDataUrl = state.photo.startsWith('data:');
        return Scaffold(
          appBar: AppBar(title: const Text('Edit member')),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _resizingPhoto ? null : () => _pickPhoto(context),
                    child: Stack(
                      children: [
                        _resizingPhoto
                            ? const SizedBox(width: 72, height: 72, child: CircularProgressIndicator())
                            : ClipOval(
                                child: state.photo.isEmpty
                                    ? Container(width: 72, height: 72, color: c.surface2, child: Icon(Icons.person_outline, size: 32, color: c.muted))
                                    : photoIsDataUrl
                                        ? Image.memory(base64Decode(state.photo.split(',').last), width: 72, height: 72, fit: BoxFit.cover)
                                        : AuthedImage(url: state.photo, width: 72, height: 72),
                              ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(color: RepwiseColors.lime, shape: BoxShape.circle, border: Border.all(color: c.surface, width: 2)),
                            child: const Icon(Icons.camera_alt, size: 13, color: RepwiseColors.plum),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
                const SizedBox(height: 12),
                TextField(controller: _phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
                const SizedBox(height: 12),
                TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 12),
                TextField(controller: _addressCtrl, decoration: const InputDecoration(labelText: 'Address')),
                const SizedBox(height: 12),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('WhatsApp opt-in'), value: state.whatsapp, onChanged: cubit.setWhatsapp),
                if (state.error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(state.error!, style: TextStyle(color: c.danger))),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: state.saving ? null : () => _save(context),
                  child: state.saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('Save'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
