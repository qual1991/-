import 'package:flutter/material.dart';
import 'package:recordpen_app/services/ble_service.dart';
import 'package:recordpen_app/pages/file_list_page.dart';
import 'package:recordpen_app/pages/settings_page.dart';

/// 设备详情页：显示设备状态 + 录音控制 + 快捷设置
class DeviceDetailPage extends StatefulWidget {
  final BleService bleService;

  const DeviceDetailPage({super.key, required this.bleService});

  @override
  State<DeviceDetailPage> createState() => _DeviceDetailPageState();
}

class _DeviceDetailPageState extends State<DeviceDetailPage> {
  late BleService _bleService;
  String? _currentFileName;

  @override
  void initState() {
    super.initState();
    _bleService = widget.bleService;
    // 首次获取设备信息和文件列表
    _bleService.getDeviceInfo();
    _bleService.getFileList();
  }

  /// 开始录音
  void _handleStartRecord() {
    _bleService.startRecording();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('开始录音...')),
    );
  }

  /// 暂停录音
  void _handlePauseRecord() {
    _bleService.pauseRecording();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已暂停录音')),
    );
  }

  /// 恢复录音
  void _handleResumeRecord() {
    _bleService.resumeRecording();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已恢复录音')),
    );
  }

  /// 停止录音
  void _handleStopRecord() {
    _bleService.stopRecording();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已停止录音')),
    );
  }

  /// 删除文件（需要确认）
  Future<void> _confirmDeleteFile(String fileName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除 "$fileName" 吗？此操作不可撤销。'),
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
      _bleService.deleteFile(fileName);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('正在删除 $fileName...')),
      );
    }
  }

  /// 格式化设备（需要确认）
  Future<void> _confirmFormatDevice() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('⚠️ 格式化设备'),
        content: const Text('此操作将删除设备上的所有录音文件，且不可恢复！\n\n确定要继续吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('确认格式化'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      _bleService.formatDevice();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('正在格式化设备...')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设备详情'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              _bleService.getDeviceInfo();
              _bleService.getFileList();
            },
          ),
        ],
      ),
      body: StreamBuilder<DeviceInfo>(
        stream: _bleService.deviceInfoStream,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final info = snapshot.data!;

          return ListView(
            children: [
              // ========== 设备信息卡片 ==========
              Card(
                margin: const EdgeInsets.all(16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.bluetooth_audio, color: Colors.blue.shade700),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              info.deviceModel.isNotEmpty ? info.deviceModel : 'AI RecordPen C3',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                          ),
                          _buildConnectionStatus(),
                        ],
                      ),
                      const Divider(height: 24),
                      // 电量
                      _buildBatteryRow(info),
                      const SizedBox(height: 8),
                      // 存储空间
                      _buildStorageRow(info),
                      const SizedBox(height: 8),
                      // 当前状态
                      _buildStatusRow(info),
                      const SizedBox(height: 8),
                      // 固件版本
                      ListTile(
                        leading: const Icon(Icons.tune),
                        title: const Text('固件版本'),
                        trailing: Text(info.firmwareVersion),
                      ),
                      // 麦克风
                      if (info.micCount == 1)
                        ListTile(
                          leading: const Icon(Iconsmic),
                          title: const Text('咪头配置'),
                          trailing: const Text('双麦克风'),
                        ),
                      // 录音格式
                      ListTile(
                        leading: const Icon(Icons.music_note),
                        title: const Text('录音格式'),
                        trailing: Text(info.recordingType == 0 ? 'MP3' : 'Opus'),
                      ),
                    ],
                  ),
                ),
              ),

              // ========== 录音控制 ==========
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '录音控制',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 16),
                      // 开始录音
                      ElevatedButton.icon(
                        onPressed: _handleStartRecord,
                        icon: const Icon(Icons.mic),
                        label: const Text('开始录音'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 48),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // 暂停/恢复行
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: info.isRecording && !info.isPaused
                                  ? _handlePauseRecord
                                  : null,
                              icon: const Icon(Icons.pause),
                              label: const Text('暂停'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: info.isPaused
                                  ? _handleResumeRecord
                                  : null,
                              icon: const Icon(Icons.play_arrow),
                              label: const Text('恢复'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // 停止录音
                      OutlinedButton.icon(
                        onPressed: info.isRecording || info.isPaused
                            ? _handleStopRecord
                            : null,
                        icon: const Icon(Icons.stop),
                        label: const Text('停止录音'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.orange,
                          minimumSize: const Size(double.infinity, 48),
                        ),
                      ),
                      // 当前录音文件
                      if (_currentFileName != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.circle, size: 12, color: Colors.red),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '录制中: $_currentFileName',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // ========== 快捷操作 ==========
              Card(
                margin: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.folder_open),
                      title: const Text('文件管理'),
                      subtitle: Text('${info.remainingCapacityMB} MB 可用'),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => FileListPage(bleService: _bleService),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.settings),
                      title: const Text('设备设置'),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SettingsPage(
                              bleService: _bleService,
                              deviceInfo: info,
                            ),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.delete_sweep, color: Colors.red),
                      title: const Text('格式化设备'),
                      onTap: _confirmFormatDevice,
                    ),
                  ],
                ),
              ),

              // ========== 断开连接 ==========
              Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await _bleService.disconnect();
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('断开连接'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey.shade300,
                    foregroundColor: Colors.black87,
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 连接状态指示器
  Widget _buildConnectionStatus() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.green.shade100,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, size: 12, color: Colors.green),
          const SizedBox(width: 4),
          const Text('已连接', style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  /// 电量行
  Widget _buildBatteryRow(DeviceInfo info) {
    Color batteryColor;
    if (info.isCharging) {
      batteryColor = Colors.green;
    } else if (info.batteryPercent > 50) {
      batteryColor = Colors.green;
    } else if (info.batteryPercent > 20) {
      batteryColor = Colors.orange;
    } else {
      batteryColor = Colors.red;
    }

    return Row(
      children: [
        Icon(Icons.battery_full, color: batteryColor, size: 20),
        const SizedBox(width: 8),
        Text(
          info.isCharging
              ? '充电中 ${info.batteryPercent}%'
              : '电量 ${info.batteryPercent}%',
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  /// 存储行
  Widget _buildStorageRow(DeviceInfo info) {
    int usedMB = info.totalCapacityMB - info.remainingCapacityMB;
    double percent = info.totalCapacityMB > 0
        ? usedMB / info.totalCapacityMB
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('存储空间', style: TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: percent,
          minHeight: 8,
          backgroundColor: Colors.grey.shade200,
          valueColor: AlwaysStoppedAnimation<Color>(
            Colors.blue.shade600,
          ),
        ),
        const SizedBox(height: 4),
        Text('${usedMB} MB / ${info.totalCapacityMB} MB'),
      ],
    );
  }

  /// 状态行
  Widget _buildStatusRow(DeviceInfo info) {
    IconData statusIcon;
    Color statusColor;
    String statusText;

    if (info.isRecording && !info.isPaused) {
      statusIcon = Icons.circle;
      statusColor = Colors.red;
      statusText = '录音中';
    } else if (info.isPaused) {
      statusIcon = Icons.pause_circle;
      statusColor = Colors.orange;
      statusText = '暂停中';
    } else {
      statusIcon = Icons.stop_circle;
      statusColor = Colors.grey;
      statusText = '未录音';
    }

    return Row(
      children: [
        Icon(statusIcon, color: statusColor, size: 20),
        const SizedBox(width: 8),
        Text(
          statusText,
          style: TextStyle(
            color: statusColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
