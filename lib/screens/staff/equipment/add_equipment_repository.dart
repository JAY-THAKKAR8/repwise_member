import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import '../../../staff_api_client.dart';

/// New equipment form — equipment.ts POST /equipment. Photos are picked+resized
/// by image_picker itself (maxWidth/maxHeight), then base64-encoded for GridFS storage.
class AddEquipmentRepository {
  const AddEquipmentRepository();

  Future<Uint8List?> pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 480, maxHeight: 480, imageQuality: 70);
    if (picked == null) return null;
    return picked.readAsBytes();
  }

  Future<void> create(Map<String, dynamic> body) => StaffApiClient.instance.post('/equipment', body);
}
