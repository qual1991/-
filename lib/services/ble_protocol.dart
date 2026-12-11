import 'dart:convert';
import 'dart:typed_data';

import 'package:recordpen_app/utils/constants.dart';

/// 博屹 AI RecordPen BLE 协议封装
/// 负责构造发送数据包和解析接收数据包
class BleProtocol {
  // ==================== CRC16 IBM 算法 ====================
  static int crcIBM(List<int> data) {
    int crc = 0x0000;
    for (int byte in data) {
      crc ^= byte;
      for (int i = 0; i < 8; i++) {
        if ((crc & 0x0001) == 1) {
          crc = (crc >> 1) ^ 0xA001;
        } else {
          crc = crc >> 1;
        }
      }
    }
    return crc & 0xFFFF;
  }

  // ==================== 构造 APP→Device 数据包 ====================
  /// 格式: [HEAD_H, HEAD_L, VERSION, CMD, LEN_H, LEN_L, DATA..., CRC_H, CRC_L]
  static List<int> buildAppToDevicePacket({
    required int cmd,
    required List<int> data,
  }) {
    int head = BleConstants.headAPPToDevice;
    int version = BleConstants.protocolVersion;
    int length = data.length;

    List<int> payload = [];
    payload.add((head >> 8) & 0xFF);
    payload.add(head & 0xFF);
    payload.add(version);
    payload.add(cmd);
    payload.add((length >> 8) & 0xFF);
    payload.add(length & 0xFF);
    payload.addAll(data);

    int crc = crcIBM(payload);
    payload.add((crc >> 8) & 0xFF);
    payload.add(crc & 0xFF);

    return payload;
  }

  // ==================== 解析 Device→APP 响应 ====================
  /// 返回: {success, cmd, data, version, error}
  static Map<String, dynamic> parseDeviceResponse(List<int> rawData) {
    if (rawData.isEmpty || rawData.length < 7) {
      return {'success': false, 'error': 'Data too short'};
    }

    try {
      int head = (rawData[0] << 8) | (rawData[1] & 0xFF);
      if (head != BleConstants.headDeviceToAPP) {
        return {'success': false, 'error': 'Invalid header: ${head.toRadixString(16)}'};
      }

      int version = rawData[2];
      int cmd = rawData[3];
      int length = (rawData[4] << 8) | (rawData[5] & 0xFF);

      int payloadEnd = 6 + length;
      if (rawData.length < payloadEnd + 2) {
        return {'success': false, 'error': 'Data incomplete'};
      }

      int receivedCrc = (rawData[payloadEnd] << 8) | (rawData[payloadEnd + 1] & 0xFF);
      List<int> crcData = rawData.sublist(0, payloadEnd);
      int calculatedCrc = crcIBM(crcData);

      if (receivedCrc != calculatedCrc) {
        return {'success': false, 'error': 'CRC mismatch'};
      }

      List<int> data = rawData.sublist(6, payloadEnd);

      return {
        'success': true,
        'cmd': cmd,
        'data': data,
        'version': version,
      };
    } catch (e) {
      return {'success': false, 'error': 'Parse error: $e'};
    }
  }

  // ==================== 辅助函数 ====================
  /// 构造时间数据包 (年,月,日,时,分,秒)
  static List<int> buildTimePacket(int year, int month, int day, int hour, int minute, int second) {
    return [
      (year - 2000) & 0xFF,
      month & 0xFF,
      day & 0xFF,
      hour & 0xFF,
      minute & 0xFF,
      second & 0xFF,
    ];
  }

  /// 构造绑定数据包 (identifier 16字节 + 删除标志1字节)
  static List<int> buildBindPacket(String identifier, {bool deleteFiles = false}) {
    List<int> data = List.filled(17, 0);
    List<int> idBytes = utf8.encode(identifier);
    for (int i = 0; i < idBytes.length && i < 16; i++) {
      data[i] = idBytes[i];
    }
    data[16] = deleteFiles ? 0x01 : 0x00;
    return data;
  }

  /// 构造文件删除数据包 (文件名最多14字节)
  static List<int> buildDeleteFilePacket(String fileName) {
    List<int> data = List.filled(14, 0);
    List<int> nameBytes = utf8.encode(fileName);
    for (int i = 0; i < nameBytes.length && i < 14; i++) {
      data[i] = nameBytes[i];
    }
    return data;
  }

  /// 构造文件下载请求数据包 (文件名14字节 + offset 4字节)
  static List<int> buildGetFilePacket(String fileName, int offset) {
    List<int> data = List.filled(18, 0);
    List<int> nameBytes = utf8.encode(fileName);
    for (int i = 0; i < nameBytes.length && i < 14; i++) {
      data[i] = nameBytes[i];
    }
    data[14] = (offset >> 24) & 0xFF;
    data[15] = (offset >> 16) & 0xFF;
    data[16] = (offset >> 8) & 0xFF;
    data[17] = offset & 0xFF;
    return data;
  }

  /// 从 data 中提取文件名
  static String? extractFileName(List<int> data, {int start = 0, int length = 14}) {
    if (data.length <= start) return null;
    int end = min(start + length, data.length);
    List<int> bytes = data.sublist(start, end);
    int realLen = bytes.indexOf(0);
    if (realLen == -1) realLen = bytes.length;
    try {
      return utf8.decode(bytes.sublist(0, realLen));
    } catch (_) {
      return null;
    }
  }

  /// 从 data 中提取文件大小（4字节，大端）
  static int extractFileSize(List<int> data, {int index = 0}) {
    if (data.length < index + 4) return 0;
    return (data[index] << 24) |
           (data[index + 1] << 16) |
           (data[index + 2] << 8) |
           (data[index + 3] & 0xFF);
  }

  static int min(int a, int b) => a < b ? a : b;
}
