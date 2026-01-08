import 'package:file_picker/file_picker.dart';

class FileService {
  static Future<List<PlatformFile>> pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
    );

    if (result == null) return [];
    return result.files;
  }

  static Future<String?> pickFolder() async {
    return await FilePicker.platform.getDirectoryPath();
  }
}
