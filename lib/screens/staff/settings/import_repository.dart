import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import '../../../staff_api_client.dart';

/// CSV bulk member import — mirrors web's settings/tabs/import.tsx
/// (members.ts POST /members/import). Existing members only, no invoices.
class ImportRepository {
  const ImportRepository();

  Future<Uint8List?> pickCsvBytes() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'tsv', 'txt'], withData: true);
    return res?.files.single.bytes;
  }

  Future<List<dynamic>> importBatch(List<Map<String, dynamic>> rows) async {
    final r = await StaffApiClient.instance.post<Map<String, dynamic>>('/members/import', {'rows': rows}, null, const Duration(seconds: 25));
    return (r['results'] as List?) ?? [];
  }
}
