import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:recordpen_app/utils/constants.dart';
import 'package:recordpen_app/services/ble_protocol.dart';

/// 设备信息模型
class DeviceInfo {
  final String name;
  final String macAddress;
  final int totalCapacityMB;
  final int remainingCapacityMB;
  bool isCharging;
  int batteryPercent;
  bool isRecording;
  bool isPaused;
  String firmwareVersion;
  bool usbSupported;
  int currentMode; // 1=普通, 2=电话
  int indicatorStatus;
  String deviceModel;
  int shutdownDuration; // 0-10 分钟
  int noiseReductionLevel; // 0-16
  bool voiceControlEnabled;
  int segmentDuration; // 0=30m,1=1h,2=2h,3=3h
  int screenBacklight; // 0=off,1=on,255=no support
  bool usbConnected;
  bool wifiSupported;
  String wifiFirmwareVersion;
  int micCount; // 1=双麦,0=单麦
  int recordingType; // 0=MP3,1=opus
  int motorFunction; // 0=无,1=开启,2=关闭
  int wifiDeviceId;

  DeviceInfo({
    this.name = '',
    this.macAddress = '',
    this.totalCapacityMB = 0,
    this.remainingCapacityMB = 0,
    this.isCharging = false,
    this.batteryPercent = 0,
    this.isRecording = false,
    this.isPaused = false,
    this.firmwareVersion = 'V1.0.0',
    this.usbSupported = false,
    this.currentMode = 1,
    this.indicatorStatus = 0,
    this.deviceModel = '',
    this.shutdownDuration = 0,
    this.noiseReductionLevel = 0,
    this.voiceControlEnabled = false,
    this.segmentDuration = 0,
    this.screenBacklight = 0xFF,
    this.usbConnected = false,
    this.wifiSupported = false,
    this.wifiFirmwareVersion = 'V1.0.1',
    this.micCount = 0,
    this.recordingType = 0,
    this.motorFunction = 0,
    this.wifiDeviceId = 0,
  });

  /// 解析 cmd:0x05 返回的 30+ 字节数据
  factory DeviceInfo.fromBytes(List<int> data) {
    if (data.length < 30) return DeviceInfo();

    return DeviceInfo(
      totalCapacityMB: BleProtocol.extractFileSize(data, index: 0),
      remainingCapacityMB: BleProtocol.extractFileSize(data, index: 4),
      isCharging: data[8] == 0x01 || data[8] == 0x02,
      batteryPercent: data[9].clamp(0, 100),
      isRecording: data[10] == 0x01,
      isPaused: data[10] == 0x02,
      firmwareVersion: '${(data[11] ~/ 100)}.${(data[11] % 100)}.${data[12]}',
      usbSupported: data[14] == 0x01,
      currentMode: data[15],
      indicatorStatus: data[16],
      deviceModel: BleProtocol.extractFileName(data, start: 17, length: 20) ?? '',
      shutdownDuration: data[38] <= 10 ? data[38] : 0,
      noiseReductionLevel: data[39] <= 16 ? data[39] : 0,
      voiceControlEnabled: data[40] == 0x01,
      segmentDuration: data[41].clamp(0, 3),
      screenBacklight: data.length > 42 ? data[42] : 0xFF,
      usbConnected: data.length > 43 ? data[43] == 0x01 : false,
      wifiSupported: data.length > 44 ? data[44] == 0x01 : false,
      wifiFirmwareVersion: data.length > 47 ? '${(data[45] ~/ 100)}.${(data[45] % 100)}.${data[46]}' : 'V1.0.1',
      micCount: data.length > 48 ? (data[48] == 1 ? 1 : 0) : 0,
      recordingType: data.length > 49 ? data[49] : 0,
      motorFunction: data.length > 50 ? data[50] : 0,
      wifiDeviceId: data.length > 51 ? data[51] : 0,
    );
  }
}

/// 录音文件模型
class RecordFile {
  final String fileName;
  final int fileSize;
  final int fileType; // 0=Call, 1=Note

  RecordFile({
    required this.fileName,
    required this.fileSize,
    required this.fileType,
  });

  String get displayName {
    // 文件名格式: 20240627195001 (yyyyMMddHHmmss)
    if (fileName.length >= 14) {
      return '${fileName.substring(0,4)}-${fileName.substring(4,6)}-${fileName.substring(6,8)} ${fileName.substring(8,10)}:${fileName.substring(10,12)}:${fileName.substring(12,14)}';
    }
    return fileName;
  }

  String get typeLabel => fileType == 0 ? '通话录音' : '笔记录音';
}

/// BLE 核心服务
class BleService {
  FlutterBluePlus _blue = FlutterBluePlus;
  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _writeChar;
  BluetoothCharacteristic? _notifyCmdChar;
  BluetoothCharacteristic? _notifyRealtimeChar;
  BluetoothCharacteristic? _notifyOfflineChar;

  StreamSubscription? _notifySub;
  StreamSubscription? _connectivitySub;

  // ========== 状态流控制器 ==========
  final _deviceInfoController = StreamController<DeviceInfo>.broadcast();
  final _fileListController = StreamController<List<RecordFile>>.broadcast();
  final _statusMessageController = StreamController<String>.broadcast();

  Stream<DeviceInfo> get deviceInfoStream => _deviceInfoController.stream;
  Stream<List<RecordFile>> get fileListStream => _fileListController.stream;
  Stream<String> get statusMessageStream => _statusMessageController.stream;

  bool isConnected = false;
  DeviceInfo? currentDeviceInfo;
  List<RecordFile> currentFileList = [];

  /// ==================== 初始化 ====================
  BleService() {
    FlutterBluePlus.adapterState.listen((state) {
      _statusMessageController.add('蓝牙状态: $state');
    });
  }

  /// ==================== 扫描与连接 ====================
  Future<void> startScan() async {
    _statusMessageController.add('开始扫描 BLE 设备...');
    try {
      await _blue.startScan(timeout: const Duration(seconds: 10));

      _blue.scanResults.listen((results) {
        for (ScanResult r in results) {
          // 匹配厂商信息 0x5c37 + 设备名包含 Xnote 或 RecordPen
          if (r.advertisementData.serviceUuids?.any((uuid) =>
              uuid.uuid.toString().toLowerCase().contains('e5e0') ||
              r.device.platformName.toLowerCase().contains('xnote') ||
              r.device.platformName.toLowerCase().contains('recordpen')) == true) {
            _statusMessageController.add('发现设备: ${r.device.platformName}');
          }
        }
      });
    } catch (e) {
      _statusMessageController.add('扫描失败: $e');
    }
  }

  Future<void> stopScan() async {
    await _blue.stopScan();
    _statusMessageController.add('停止扫描');
  }

  /// 连接到指定设备
  Future<void> connectToDevice(BluetoothDevice device) async {
    try {
      await device.connect();
      _connectedDevice = device;
      isConnected = true;
      _statusMessageController.add('已连接到: ${device.platformName}');

      // 发现 Services
      List<BluetoothCharacteristic> chars = await device.discoverServices().first.then((_) => []);
      // 实际需要在 discoverServices 后获取
      await _setupCharacteristics(device);

      // 设置时间
      await _setDeviceTime();

      // 获取设备信息
      await getDeviceInfo();

      _statusMessageController.add('连接成功');
    } catch (e) {
      _statusMessageController.add('连接失败: $e');
      isConnected = false;
    }
  }

  Future<void> _setupCharacteristics(BluetoothDevice device) async {
    try {
      // 获取 Control Service 的各个 Characteristic
      final service = await device.readCharacteristic(
        BluetoothCharacteristicUuid.fromString(BleConstants.charWriteWithoutResp),
      );

      // 通过 UUID 直接获取（简化方式）
      _writeChar = await device.characteristics.firstWhereOrNull(
        (c) => c.uuid.toString().toLowerCase() == BleConstants.charWriteWithoutResp.toLowerCase(),
      );

      _notifyCmdChar = await device.characteristics.firstWhereOrNull(
        (c) => c.uuid.toString().toLowerCase() == BleConstants.charNotifyCmd.toLowerCase(),
      );

      _notifyRealtimeChar = await device.characteristics.firstWhereOrNull(
        (c) => c.uuid.toString().toLowerCase() == BleConstants.charNotifyRealtime.toLowerCase(),
      );

      _notifyOfflineChar = await device.characteristics.firstWhereOrNull(
        (c) => c.uuid.toString().toLowerCase() == BleConstants.charNotifyOffline.toLowerCase(),
      );

      // 设置 Notify 监听
      if (_notifyCmdChar != null) {
        await _notifyCmdChar!.setNotifyValue(true);
        _notifyCmdChar!.value.listen(_handleNotifyCommand);
      }
      if (_notifyRealtimeChar != null) {
        await _notifyRealtimeChar!.setNotifyValue(true);
        _notifyRealtimeChar!.value.listen(_handleNotifyRealtime);
      }
      if (_notifyOfflineChar != null) {
        await _notifyOfflineChar!.setNotifyValue(true);
        _notifyOfflineChar!.value.listen(_handleNotifyOffline);
      }
    } catch (e) {
      _statusMessageController.add('设置 Characteristic 失败: $e');
    }
  }

  /// ==================== 协议命令封装 ====================

  /// A. 获取序列号 (cmd: 0x01)
  Future<void> getSerialNumber() async {
    _sendCommand(BleConstants.cmdGetSerialNumber, []);
    _statusMessageController.add('发送: 获取序列号');
  }

  /// B. 获取绑定信息 (cmd: 0x02)
  Future<void> getBindingInfo() async {
    _sendCommand(BleConstants.cmdGetBindingInfo, []);
    _statusMessageController.add('发送: 获取绑定信息');
  }

  /// C. 绑定设备 (cmd: 0x03)
  Future<void> bindDevice(String identifier, {bool deleteFiles = false}) async {
    List<int> data = BleProtocol.buildBindPacket(identifier, deleteFiles: deleteFiles);
    _sendCommand(BleConstants.cmdBindUnbind, data);
    _statusMessageController.add('发送: 绑定设备 ($identifier)');
  }

  /// D. 设置时间 (cmd: 0x04)
  Future<void> _setDeviceTime() async {
    final now = DateTime.now();
    List<int> data = BleProtocol.buildTimePacket(
      now.year, now.month, now.day,
      now.hour, now.minute, now.second,
    );
    _sendCommand(BleConstants.cmdSetTime, data);
    _statusMessageController.add('已设置设备时间');
  }

  /// E. 获取设备信息 (cmd: 0x05)
  Future<void> getDeviceInfo() async {
    _sendCommand(BleConstants.cmdGetDeviceInfo, []);
    _statusMessageController.add('发送: 获取设备信息');
  }

  /// F. 开始录音 (cmd: 0x06)
  Future<void> startRecording() async {
    _sendCommand(BleConstants.cmdStartRecord, []);
    _statusMessageController.add('发送: 开始录音');
  }

  /// G. 停止录音 (cmd: 0x07)
  Future<void> stopRecording() async {
    _sendCommand(BleConstants.cmdStopRecord, []);
    _statusMessageController.add('发送: 停止录音');
  }

  /// H. 暂停录音 (cmd: 0x08)
  Future<void> pauseRecording() async {
    _sendCommand(BleConstants.cmdPauseRecord, []);
    _statusMessageController.add('发送: 暂停录音');
  }

  /// I. 恢复录音 (cmd: 0x09)
  Future<void> resumeRecording() async {
    _sendCommand(BleConstants.cmdResumeRecord, []);
    _statusMessageController.add('发送: 恢复录音');
  }

  /// J. 获取文件列表 (cmd: 0x0A)
  Future<void> getFileList() async {
    _sendCommand(BleConstants.cmdGetFileList, []);
    _statusMessageController.add('发送: 获取文件列表');
  }

  /// K. 获取文件数据 (cmd: 0x0B) — 下载文件
  Future<void> downloadFile(String fileName, {int offset = 0}) async {
    List<int> data = BleProtocol.buildGetFilePacket(fileName, offset);
    _sendCommand(BleConstants.cmdGetFileData, data);
    _statusMessageController.add('发送: 下载文件 ($fileName, offset=$offset)');
  }

  /// L. 停止获取文件 (cmd: 0x0C)
  Future<void> stopGetFile() async {
    _sendCommand(BleConstants.cmdStopGetFile, []);
    _statusMessageController.add('发送: 停止获取文件');
  }

  /// M. 删除文件 (cmd: 0x0D)
  Future<void> deleteFile(String fileName) async {
    List<int> data = BleProtocol.buildDeleteFilePacket(fileName);
    _sendCommand(BleConstants.cmdDeleteFile, data);
    _statusMessageController.add('发送: 删除文件 ($fileName)');
  }

  /// O. 格式化设备 (cmd: 0x10)
  Future<void> formatDevice() async {
    _sendCommand(BleConstants.cmdFormatDevice, []);
    _statusMessageController.add('发送: 格式化设备');
  }

  /// P. 设置指示灯状态 (cmd: 0x11)
  Future<void> setIndicatorLight(bool on) async {
    _sendCommand(BleConstants.cmdSetIndicatorLight, [on ? 0x01 : 0x00]);
    _statusMessageController.add('发送: 设置指示灯 (${on ? "开" : "关"}))');
  }

  /// Q. 恢复出厂设置 (cmd: 0x12)
  Future<void> factoryReset() async {
    _sendCommand(BleConstants.cmdFactoryReset, []);
    _statusMessageController.add('发送: 恢复出厂设置');
  }

  /// R. 设置 USB 支持 (cmd: 0x13)
  Future<void> setUSB(bool enabled) async {
    _sendCommand(BleConstants.cmdSetUSB, [enabled ? 0x01 : 0x00]);
    _statusMessageController.add('发送: 设置 USB ($enabled)');
  }

  /// S. 设置声控开关 (cmd: 0x14)
  Future<void> setVoiceControl(bool enabled) async {
    _sendCommand(BleConstants.cmdSetVoiceControl, [enabled ? 0x01 : 0x00]);
    _statusMessageController.add('发送: 设置声控录音 ($enabled)');
  }

  /// T. 获取录音信息 (cmd: 0x15)
  Future<void> getRecordingInfo() async {
    _sendCommand(BleConstants.cmdGetRecordingInfo, []);
    _statusMessageController.add('发送: 获取录音信息');
  }

  /// U. 设置分段录音时长 (cmd: 0x16)
  Future<void> setSegmentDuration(int duration) async {
    // 0=30m, 1=1h, 2=2h, 3=3h
    _sendCommand(BleConstants.cmdSetSegmentDuration, [duration.clamp(0, 3)]);
    _statusMessageController.add('发送: 设置分段时长 (${duration}min)');
  }

  /// V. 设置降噪等级 (cmd: 0x17)
  Future<void> setNoiseReduction(int level) async {
    _sendCommand(BleConstants.cmdSetNoiseReduction, [level.clamp(0, 16)]);
    _statusMessageController.add('发送: 设置降噪等级 ($level)');
  }

  /// W. 设置手机类型 (cmd: 0x18)
  Future<void> setPhoneType() async {
    _sendCommand(BleConstants.cmdSetPhoneType, [BleConstants.cmdSetPhoneTypeANDROID]);
    _statusMessageController.add('发送: 设置手机类型为 Android');
  }

  /// Y. 屏幕常亮开关 (cmd: 0x1A)
  Future<void> setScreenAlwaysOn(bool enabled) async {
    _sendCommand(BleConstants.cmdSetScreenAlwaysOn, [enabled ? 0x01 : 0x00]);
    _statusMessageController.add('发送: 设置屏幕常亮 ($enabled)');
  }

  /// Z. WiFi 快传开关 (cmd: 0x1B)
  Future<void> setWiFiTransfer(bool enabled) async {
    _sendCommand(BleConstants.cmdSetWiFiTransfer, [enabled ? 0x01 : 0x00]);
    _statusMessageController.add('发送: 设置 WiFi 快传 ($enabled)');
  }

  /// ==================== 内部方法 ====================

  /// 发送命令到设备
  void _sendCommand(int cmd, List<int> data) {
    if (_writeChar == null || !isConnected) {
      _statusMessageController.add('未连接设备，无法发送命令');
      return;
    }

    try {
      List<int> packet = BleProtocol.buildAppToDevicePacket(cmd: cmd, data: data);
      _writeChar!.write(packet, withoutResponse: true);
      _statusMessageController.add('✅ 发送 CMD: 0x${cmd.toRadixString(16).padLeft(2, '0').toUpperCase()}');
    } catch (e) {
      _statusMessageController.add('❌ 发送失败: $e');
    }
  }

  /// 处理 Command NOTIFY (cmd: 0xE5E2)
  void _handleNotifyCommand(List<int> value) {
    Map<String, dynamic> result = BleProtocol.parseDeviceResponse(value);
    if (result['success'] == true) {
      int cmd = result['cmd'] as int;
      List<int> data = result['data'] as List<int>;

      _statusMessageController.add('📥 收到 CMD 0x${cmd.toRadixString(16).padLeft(2, '0').toUpperCase()}');

      switch (cmd) {
        case BleConstants.cmdGetDeviceInfo:
          currentDeviceInfo = DeviceInfo.fromBytes(data);
          _deviceInfoController.add(currentDeviceInfo!);
          break;
        case BleConstants.cmdGetFileList:
          // 可能多条，每条包含文件名
          String? fileName = BleProtocol.extractFileName(data, length: 14);
          if (fileName != null) {
            int fileSize = BleProtocol.extractFileSize(data, index: 14);
            int fileType = data.length > 18 ? data[18] : 0;
            currentFileList.add(RecordFile(fileName: fileName, fileSize: fileSize, fileType: fileType));
            _fileListController.add(List.from(currentFileList));
          } else if (data.isNotEmpty && data[0] == 0x02) {
            // 0x02 = end
            _statusMessageController.add('文件列表获取完成');
          }
          break;
        default:
          _statusMessageController.add('CMD 0x${cmd.toRadixString(16).padLeft(2, '0').toUpperCase()} 已处理');
      }
    } else {
      _statusMessageController.add('❌ 解析失败: ${result['error']}');
    }
  }

  /// 处理实时数据 NOTIFY (cmd: 0xE5E3)
  void _handleNotifyRealtime(List<int> value) {
    // 用于录音时实时音量、波形等
    _statusMessageController.add('📊 实时数据: ${value.length} bytes');
  }

  /// 处理离线数据 NOTIFY (cmd: 0xE5E4)
  void _handleNotifyOffline(List<int> value) {
    // 用于文件数据传输
    _statusMessageController.add('📁 离线数据接收: ${value.length} bytes');
  }

  /// ==================== 资源释放 ====================
  Future<void> disconnect() async {
    try {
      if (_connectedDevice != null) {
        await _connectedDevice!.disconnect();
      }
      await _notifySub?.cancel();
      isConnected = false;
      _statusMessageController.add('已断开连接');
    } catch (e) {
      _statusMessageController.add('断开失败: $e');
    }
  }

  void dispose() {
    _deviceInfoController.close();
    _fileListController.close();
    _statusMessageController.close();
  }
}

extension on List<BluetoothCharacteristic> {
  Future<T?> firstWhereOrNull<T>(bool Function(BluetoothCharacteristic) test) async {
    for (var item in this) {
      if (test(item)) return item as T?;
    }
    return null;
  }
}
