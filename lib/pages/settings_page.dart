import 'package:flutter/material.dart';
import 'package:recordpen_app/services/ble_service.dart';

/// 设备设置页：声控、降噪、分段时长等配置
class SettingsPage extends StatefulWidget {
  final BleService bleService;
  final DeviceInfo deviceInfo;

  const SettingsPage({
    super.key,
    required this.bleService,
    required this.deviceInfo,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late BleService _bleService;
  late DeviceInfo _deviceInfo;

  // 当前设置值
  late bool _voiceControlEnabled;
  late int _segmentDuration; // 0=30m, 1=1h, 2=2h, 3=3h
  late int _noiseReductionLevel; // 0-16
  late bool _indicatorLightOn;
  late bool _usbSupported;
  late bool _screenAlwaysOn;

  @override
  void initState() {
    super.initState();
    _bleService = widget.bleService;
    _deviceInfo = widget.deviceInfo;

    _voiceControlEnabled = _deviceInfo.voiceControlEnabled;
    _segmentDuration = _deviceInfo.segmentDuration;
    _noiseReductionLevel = _deviceInfo.noiseReductionLevel;
    _indicatorLightOn = _deviceInfo.indicatorStatus == 0x01;
    _usbSupported = _deviceInfo.usbSupported;
    _screenAlwaysOn = _deviceInfo.screenBacklight == 0x01;
  }

  /// 分段录音时长选项
  final List<DropdownMenuItem<int>> _segmentDurationItems = const [
    DropdownMenuItem(value: 0, child: Text('30 分钟')),
    DropdownMenuItem(value: 1, child: Text('1 小时')),
    DropdownMenuItem(value: 2, child: Text('2 小时')),
    DropdownMenuItem(value: 3, child: Text('3 小时')),
  ];

  /// 降噪等级滑块
  void _updateNoiseReduction(int value) {
    setState(() => _noiseReductionLevel = value);
    _bleService.setNoiseReduction(value);
  }

  /// 声控录音开关
  void _toggleVoiceControl(bool value) {
    setState(() => _voiceControlEnabled = value);
    _bleService.setVoiceControl(value);
  }

  /// 指示灯开关
  void _toggleIndicatorLight(bool value) {
    setState(() => _indicatorLightOn = value);
    _bleService.setIndicatorLight(value);
  }

  /// USB 拷贝开关
  void _toggleUSB(bool value) {
    setState(() => _usbSupported = value);
    _bleService.setUSB(value);
  }

  /// 屏幕常亮开关
  void _toggleScreenAlwaysOn(bool value) {
    setState(() => _screenAlwaysOn = value);
    _bleService.setScreenAlwaysOn(value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设备设置'),
      ),
      body: ListView(
        children: [
          // ========== 录音设置 ==========
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              '录音设置',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue),
            ),
          ),

          // 声控录音
          SwitchListTile(
            title: const Text('声控录音'),
            subtitle: Text(_voiceControlEnabled ? '开启（检测到声音自动录音）' : '关闭'),
            value: _voiceControlEnabled,
            onChanged: _toggleVoiceControl,
          ),
          const Divider(height: 1),

          // 分段录音时长
          ListTile(
            title: const Text('分段录音时长'),
            subtitle: Text(_segmentDurationItems[_segmentDuration].child as Text),
            trailing: DropdownButton<int>(
              value: _segmentDuration,
              items: _segmentDurationItems,
              onChanged: (value) {
                if (value != null) {
                  setState(() => _segmentDuration = value);
                  _bleService.setSegmentDuration(value);
                }
              },
            ),
          ),
          const Divider(height: 1),

          // 降噪等级
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 16, top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('降噪等级'),
                    Text('$_noiseReductionLevel / 16'),
                  ],
                ),
                Slider(
                  value: _noiseReductionLevel.toDouble(),
                  min: 0,
                  max: 16,
                  divisions: 16,
                  label: '$_noiseReductionLevel',
                  onChanged: _updateNoiseReduction,
                ),
              ],
            ),
          ),

          // ========== 系统设置 ==========
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              '系统设置',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue),
            ),
          ),

          // 指示灯状态
          SwitchListTile(
            title: const Text('指示灯'),
            subtitle: Text(_indicatorLightOn ? '开启' : '关闭'),
            value: _indicatorLightOn,
            onChanged: _toggleIndicatorLight,
          ),
          const Divider(height: 1),

          // USB 拷贝
          SwitchListTile(
            title: const Text('USB 文件传输'),
            subtitle: Text(_usbSupported ? '开启（可通过 USB 连接电脑）' : '关闭'),
            value: _usbSupported,
            onChanged: _toggleUSB,
          ),
          const Divider(height: 1),

          // 屏幕常亮
          SwitchListTile(
            title: const Text('屏幕常亮'),
            subtitle: Text(_screenAlwaysOn ? '开启' : '关闭'),
            value: _screenAlwaysOn,
            onChanged: _toggleScreenAlwaysOn,
          ),

          // ========== 关于 WiFi 快传 ==========
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 24, 16, 8),
            child: Text(
              'WiFi 快传（V2）',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue),
            ),
          ),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: ListTile(
              leading: const Icon(Icons.wifi),
              title: const Text('WiFi 快传开关'),
              subtitle: const Text('通过 WiFi TCP 高速下载录音文件（需要先获取 SSID+密码）'),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('WiFi 快传功能将在 V2 版本中完整实现'),
                  ),
                );
              },
            ),
          ),

          // ========== OTA 固件升级 ==========
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              '固件升级',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blue),
            ),
          ),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: ListTile(
              leading: const Icon(Icons.system_update),
              title: const Text('OTA 固件升级'),
              subtitle: Text('当前版本: ${widget.deviceInfo.firmwareVersion}'),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('OTA 升级功能将在 V2 版本中实现'),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
