import 'package:flutter/material.dart';
import 'package:recordpen_app/services/ble_service.dart';

/// 文件管理页：查看、下载、删除录音文件
class FileListPage extends StatefulWidget {
  final BleService bleService;

  const FileListPage({super.key, required this.bleService});

  @override
  State<FileListPage> createState() => _FileListPageState();
}

class _FileListPageState extends State<FileListPage> {
  late BleService _bleService;
  int? _downloadingFileSize;

  @override
  void initState() {
    super.initState();
    _bleService = widget.bleService;
  }

  /// 刷新文件列表
  void _refreshFiles() {
    _bleService.getFileList();
  }

  /// 下载文件
  Future<void> _downloadFile(RecordFile file) async {
    if (_downloadingFileSize != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('正在下载中，请稍候...')),
      );
      return;
    }

    setState(() => _downloadingFileSize = file.fileSize);

    // 提示用户保存路径（实际项目中可用 document_picker）
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('开始下载: ${file.fileName} (${_formatFileSize(file.fileSize)})'),
        duration: const Duration(seconds: 2),
      ),
    );

    try {
      // 发起下载请求（通过 BLE NOTIFY 接收数据）
      _bleService.downloadFile(file.fileName);

      // TODO: 实际下载逻辑需要结合 storage_service.dart 保存到本地文件系统
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('下载失败: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingFileSize = null);
    }
  }

  /// 格式化文件大小
  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// 确认删除文件
  Future<void> _confirmDeleteFile(RecordFile file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除 "${file.fileName}" 吗？\n大小: ${_formatFileSize(file.fileSize)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      _bleService.deleteFile(file.fileName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('正在删除 ${file.fileName}...')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('录音文件'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshFiles,
          ),
        ],
      ),
      body: StreamBuilder<List<RecordFile>>(
        stream: _bleService.fileListStream,
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inbox, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  const Text('暂无录音文件', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    onPressed: _refreshFiles,
                    icon: const Icon(Icons.refresh),
                    label: const Text('刷新'),
                  ),
                ],
              ),
            );
          }

          final files = snapshot.data!;

          return ListView.builder(
            itemCount: files.length,
            itemBuilder: (context, index) {
              final file = files[index];

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: file.fileType == 0
                        ? Colors.blue.shade100
                        : Colors.green.shade100,
                    child: Icon(
                      file.fileType == 0
                          ? Icons.phone
                          : Icons.notes,
                      color: file.fileType == 0
                          ? Colors.blue.shade700
                          : Colors.green.shade700,
                    ),
                  ),
                  title: Text(
                    file.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text('${file.typeLabel} · ${_formatFileSize(file.fileSize)}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 下载按钮
                      IconButton(
                        icon: _downloadingFileSize != null && _downloadingFileSize == file.fileSize
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.download),
                        onPressed: _downloadingFileSize == null
                            ? () => _downloadFile(file)
                            : null,
                        tooltip: '下载文件',
                      ),
                      // 删除按钮
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => _confirmDeleteFile(file),
                        tooltip: '删除文件',
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
