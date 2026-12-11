# AI RecordPen C3 — Android BLE 控制 App

博屹 AI RecordPen C3 智能录音笔的官方 Bluetooth Low Energy (BLE) 控制 Android App。

## 📱 功能概览

- **蓝牙连接**：扫描并连接 RecordPen C3 设备（Service UUID: `0xE5E0`）
- **绑定管理**：绑定/解绑设备（手机号或用户 ID）
- **设备信息**：实时显示电量、存储空间、固件版本等
- **录音控制**：开始/暂停/恢复/停止录音
- **文件管理**：查看文件列表、下载/删除录音文件
- **设备设置**：声控录音、降噪等级、分段时长、指示灯开关等
- **WiFi 快传**（V2）：通过 WiFi TCP 高速下载
- **OTA 升级**（V2）：蓝牙通道固件升级

## 🏗 技术栈

| 项目 | 选型 |
|------|------|
| 开发框架 | Flutter 3.x |
| 语言 | Dart |
| BLE 通信 | `flutter_blue_plus: ^1.30.0` |
| 本地存储 | `path_provider` + `shared_preferences` |
| 权限管理 | `permission_handler: ^11.0.0` |
| UI 风格 | Material Design 3 |

## 🚀 快速开始

### 1. 环境准备

#### Android 开发环境
```bash
# 安装 JDK 17
# Android Studio 2022.2+
# Flutter SDK 3.0+
```

#### Flutter 安装检查
```bash
flutter doctor
flutter --version
```

### 2. 克隆并配置项目

```bash
cd recordpen_app
flutter pub get
```

### 3. 运行 App

```bash
# 连接 Android 设备（开启 USB 调试）
flutter devices

# 运行
flutter run
```

## 📦 打包 APK

### Debug 模式
```bash
flutter build apk --debug
```

### Release 模式（未签名）
```bash
flutter build apk --release
```

### Release 模式（签名）

#### 生成密钥文件
```bash
keytool -genkey -v -keystore ~/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

#### 配置密钥
在 `android/` 目录下创建 `key.properties` 文件：
```properties
storePassword=<your_store_password>
keyPassword=<your_key_password>
keyAlias=upload
storeFile=<path/to/upload-keystore.jks>
```

#### `android/app/build.gradle.kts` 中添加：
```kotlin
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        release {
            storeFile = file(keystoreProperties["storeFile"])
            storePassword = keystoreProperties["storePassword"] as String
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
```

#### 打包
```bash
flutter build apk --release
```

生成的 APK 位于：`build/app/outputs/flutter-apk/app-release.apk`

## 🔧 协议实现说明

### BLE Service UUID
- **控制服务**: `0xE5E0`
  - 写指令（APP→Device）: `0xE5E1` — WRITE_WITHOUT_RESPONSE
  - 收指令（Device→APP）: `0xE5E2` — NOTIFY
  - 实时数据（Device→APP）: `0xE5E3` — NOTIFY
  - 离线数据（Device→APP）: `0xE5E4` — NOTIFY

### 数据包格式
```
APP→Device: [0xFF, HEAD_H, HEAD_L, VERSION, CMD, LEN_H, LEN_L, DATA..., CRC_H, CRC_L]
Device→APP: [0xFF, HEAD_H, HEAD_L, VERSION, CMD, LEN_H, LEN_L, DATA..., CRC_H, CRC_L]
```

### CRC16 算法
使用 IBM CRC16 多项式：
```dart
int crcIBM(List<int> data) {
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
```

### 主要命令码 (CMD)
| CMD | 名称 | 方向 | 说明 |
|-----|------|------|------|
| 0x01 | 获取序列号 | APP→Dev | 读取设备唯一 ID |
| 0x02 | 获取绑定信息 | APP→Dev | 查询是否被他人绑定 |
| 0x03 | 绑定/解绑 | APP→Dev | 绑定手机或用户 ID |
| 0x05 | 获取设备信息 | APP→Dev | 电量、存储、型号等 |
| 0x06 | 开始录音 | APP→Dev | 启动录音 |
| 0x07 | 停止录音 | APP→Dev | 结束录音 |
| 0x0A | 获取文件列表 | APP→Dev | 列出所有录音文件 |
| 0x0B | 获取文件数据 | APP→Dev | 下载录音文件 |
| 0x0D | 删除文件 | APP→Dev | 删除指定文件 |
| 0x10 | 格式化设备 | APP→Dev | 清除所有数据 |
| 0x17 | 设置降噪等级 | APP→Dev | 0-16 级 |

详细协议请参考：`博屹 AI RecordPen Protocol(C3).pdf`

## ⚠️ 已知限制

1. **iOS 支持**：V1 仅支持 Android，iOS 版本需 Xcode 和 Apple 开发者账号（计划 V3）
2. **音频播放**：V1 仅提供下载，不支持在线播放（需解码 MP3/Opus）
3. **WiFi 传输**：WiFi 快传（TCP）和 OTA 升级仅在 V2 中完整实现
4. **AI 转文字**：需对接后端 AI 服务，不在当前范围

## 📝 后续开发计划

### V2 功能
- [ ] WiFi TCP 高速下载（网关 IP: `192.168.200.1:8475`）
- [ ] OTA 固件升级（Service UUID: `0xF5F0`）
- [ ] 录音实时波形/音量显示
- [ ] 多设备切换管理

### V3 功能
- [ ] iOS 版本
- [ ] 云同步备份
- [ ] AI 语音转文字（对接 API）
- [ ] 多人共享账本/设备

## 🐛 常见问题排查

### Q: 蓝牙扫描不到设备？
**A:** 
1. 确认录音笔已开机并进入配对模式
2. 检查 Android 定位权限是否授予
3. 确认距离在 5 米以内
4. 尝试重启蓝牙和设备

### Q: 连接成功但无响应？
**A:**
1. 确认设备未被其他 App 绑定
2. 调用 `cmd: 0x03` 绑定你的设备
3. 检查 CRC16 校验是否匹配

### Q: 无法下载文件？
**A:**
1. 文件可能较大，需要耐心等待
2. 确保外部存储权限已授权
3. WiFi 高速下载需先在设备端开启 WiFi 快传

### Q: Gradle 构建失败？
**A:**
```bash
# 清缓存
flutter clean
flutter pub get
# 更新 Gradle
cd android && ./gradlew wrapper --gradle-version 8.5
cd .. && flutter build apk
```

## 📄 许可证

本项目仅供学习研究使用。

## 👤 联系方式

如有问题或建议，请联系博屹科技或在此 Issue 下反馈。
