import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:recordpen_app/services/ble_service.dart';
import 'package:recordpen_app/pages/device_detail_page.dart';

/// 首页：蓝牙扫描 + 设备列表
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late BleService _bleService;
  List<ScanResult> _scanResults = [];
  String _statusMessage = '准备就绪';
  bool _isScanning = false;
  BluetoothDevice? _selectedDevice;

  @override
  void initState() {
    super.initState();
    _bleService = BleService();
    _controller = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();
    _requestPermissions();
    _listenToStatusMessages();
  }

  /// 申请权限（Android）
  Future<void> _requestPermissions() async {
    // Android 12+ 需要定位权限才能扫描 BLE
    if (await Permission.locationWhenInUse.request().isGranted) {
      if (await Permission.bluetooth.request().isGranted &&
          await Permission.bluetoothScan.request().isGranted &&
          await Permission.bluetoothConnect.request().isGranted) {
        setState(() => _statusMessage = '权限已获取');
      }
    }
  }

  /// 监听状态消息
  void _listenToStatusMessages() {
    _bleService.statusMessageStream.listen((msg) {
      setState(() => _statusMessage = msg);
    });
  }

  /// 开始扫描
  Future<void> _startScan() async {
    setState(() {
      _isScanning = true;
      _scanResults = [];
    });

    _bleService.startScan();

    // 监听扫描结果
    FlutterBluePlus.scanResults.listen((results) {
      // 过滤重复设备
      final Map<String, ScanResult> deviceMap = {};
      for (var r in results) {
        final id = r.device.id.toString();
        if (!deviceMap.containsKey(id)) {
          deviceMap[id] = r;
        }
      }
      setState(() {
        _scanResults = deviceMap.values.toList();
      });
    });

    // 5 秒后自动停止
    Future.delayed(const Duration(seconds: 5), () {
      _bleService.stopScan();
      if (mounted) setState(() => _isScanning = false);
    });
  }

  /// 连接设备
  Future<void> _connectToDevice(BluetoothDevice device) async {
    try {
      await _bleService.connectToDevice(device);
      _selectedDevice = device;

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DeviceDetailPage(bleService: _bleService),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('连接失败: $e')),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _bleService.disconnect();
    _bleService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 录音笔'),
        actions: [
          IconButton(
            icon: _isScanning ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ) : const Icon(Icons.refresh),
            onPressed: _isScanning ? null : _startScan,
          ),
        ],
      ),
      body: Column(
        children: [
          // 状态栏
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Colors.blue.shade50,
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _statusMessage,
                    style: TextStyle(color: Colors.blue.shade700),
                  ),
                ),
              ],
            ),
          ),

          // 说明文字
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '博屹 AI RecordPen C3 控制 App',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  '点击 "搜索设备" 按钮开始扫描附近的录音笔。\n支持功能：录音控制、文件管理、设备设置、固件升级。',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ],
            ),
          ),

          // 设备列表
          Expanded(
            child: _scanResults.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.bluetooth_searching, size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 16),
                        Text(
                          '未找到设备',
                          style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton.icon(
                          onPressed: _startScan,
                          icon: const Icon(Icons.refresh),
                          label: const Text('重新搜索'),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: _scanResults.length,
                    itemBuilder: (context, index) {
                      final result = _scanResults[index];
                      final name = result.device.platformName.isNotEmpty
                          ? result.device.platformName
                          : '未知设备';

                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: ListTile(
                          leading: const Icon(Icons.bluetooth_audio),
                          title: Text(name),
                          subtitle: Text(result.device.id.toString()),
                          trailing: IconButton(
                            icon: const Icon(Icons.link),
                            onPressed: () => _connectToDevice(result.device),
                          ),
                          onTap: () => _connectToDevice(result.device),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _startScan,
        icon: _isScanning
            ? AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  return Transform.rotate(
                    angle: _controller.value * 2.0 * 3.14159,
                    child: const Icon(Icons.refresh, size: 20),
                  );
                },
              )
            : const Icon(Icons.search),
        label: Text(_isScanning ? '扫描中...' : '搜索设备'),
      ),
    );
  }
}
