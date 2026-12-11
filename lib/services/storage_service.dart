import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// 本地存储服务：下载录音文件的实际保存
class StorageService {
  /// 获取外部存储目录（公共音频目录）
  Future<String> getDownloadDirectory() async {
    final dir = await getExternalStorageDirectory();
    if (dir == null) throw Exception('无法获取存储目录');

    // 创建录音笔子目录
    final recordPenDir = Directory('${dir.path}/RecordPen');
    if (!await recordPenDir.exists()) {
      await recordPenDir.create(recursive: true);
    }

    return recordPenDir.path;
  }

  /// 保存录音文件到本地
  /// [fileData] 音频数据
  /// [fileName] 文件名（如 20240627195001.mp3）
  Future<String> saveRecordingFile(List<int> fileData, String fileName) async {
    final downloadPath = await getDownloadDirectory();
    final filePath = '$downloadPath/$fileName';

    final file = File(filePath);
    await file.writeAsBytes(fileData);

    return filePath;
  }

  /// 格式化文件大小
  static String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
