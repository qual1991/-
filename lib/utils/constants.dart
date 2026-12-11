/// 博屹 AI RecordPen C3 BLE 通信协议常量
class BleConstants {
  // ========== Service UUID ==========
  static const String controlServiceUuid = '0000e5e0-0000-1000-8000-00805f9b34fb';
  static const String otaServiceUuid = '0000f5f0-0000-1000-8000-00805f9b34fb';

  // ========== Control Characteristics ==========
  static const String charWriteWithoutResp = '0000e5e1-0000-1000-8000-00805f9b34fb'; // APP→Device 写指令
  static const String charNotifyCmd = '0000e5e2-0000-1000-8000-00805f9b34fb'; // Device→APP 收指令
  static const String charNotifyRealtime = '0000e5e3-0000-1000-8000-00805f9b34fb'; // 实时数据
  static const String charNotifyOffline = '0000e5e4-0000-1000-8000-00805f9b34fb'; // 离线数据

  // ========== OTA Characteristics ==========
  static const String charOtaRx = '0000f5f1-0000-1000-8000-00805f9b34fb';
  static const String charOtaTx = '0000f5f2-0000-1000-8000-00805f9b34fb';

  // ========== 协议头 ==========
  static const int headAPPToDevice = 0xD22D; // 0xFF D2 2D
  static const int headDeviceToAPP = 0x2DD2; // 0xFF 2D D2
  static const int protocolVersion = 0x02;

  // ========== 命令码 (CMD) ==========
  static const int cmdGetSerialNumber = 0x01;
  static const int cmdGetBindingInfo = 0x02;
  static const int cmdBindUnbind = 0x03;
  static const int cmdSetTime = 0x04;
  static const int cmdGetDeviceInfo = 0x05;
  static const int cmdStartRecord = 0x06;
  static const int cmdStopRecord = 0x07;
  static const int cmdPauseRecord = 0x08;
  static const int cmdResumeRecord = 0x09;
  static const int cmdGetFileList = 0x0A;
  static const int cmdGetFileData = 0x0B;
  static const int cmdStopGetFile = 0x0C;
  static const int cmdDeleteFile = 0x0D;
  static const int cmdReportStatus = 0x0F; // Device→APP
  static const int cmdFormatDevice = 0x10;
  static const int cmdSetIndicatorLight = 0x11;
  static const int cmdFactoryReset = 0x12;
  static const int cmdSetUSB = 0x13;
  static const int cmdSetVoiceControl = 0x14;
  static const int cmdGetRecordingInfo = 0x15;
  static const int cmdSetSegmentDuration = 0x16;
  static const int cmdSetNoiseReduction = 0x17;
  static const int cmdSetPhoneType = 0x18;
  static const int cmdVoiceControlStatus = 0x19; // Device→APP
  static const int cmdSetScreenAlwaysOn = 0x1A;
  static const int cmdSetWiFiTransfer = 0x1B;
  static const int cmdGetWiFiSSID = 0x1F;
  static const int cmdWiFiConnect = 0x20; // TCP 连接通知
  static const int cmdGetWiFiVersion = 0x22;
  static const int cmdSetPhoneTypeANDROID = 0x00;
  static const int cmdSetPhoneTypeIOS = 0x01;

  // ========== WiFi 网关 ==========
  static const String wifiGatewayIP = '192.168.200.1';
  static const int wifiGatewayPort = 8475;

  // ========== 文件大小常量 ==========
  static const int maxFileNameLength = 14;
}
