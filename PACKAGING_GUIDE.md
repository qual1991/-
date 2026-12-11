# 📱 Android APK 本地打包完整操作指南

## 一、环境依赖安装

### 1.1 安装 JDK 17

```bash
# Windows (使用 chocolatey)
choco install openjdk -y --version 17

# 验证安装
java -version
javac -version
```

### 1.2 安装 Android Studio

- 下载地址：https://developer.android.com/studio
- 安装时勾选以下组件：
  - ✅ Android SDK Command-line Tools
  - ✅ Android SDK Build-Tools
  - ✅ Android Emulator（可选）
  - ✅ Android SDK Platform-Tools

### 1.3 配置环境变量（Windows）

在系统环境变量中添加：
```
ANDROID_HOME = C:\Users\Administrator\AppData\Local\Android\Sdk
PATH += %ANDROID_HOME%\platform-tools
PATH += %ANDROID_HOME%\cmdline-tools\bin
```

### 1.4 安装 Flutter SDK

- 下载：https://flutter.dev/docs/development/tools/sdk/releases
- 解压到 `C:\src\flutter`
- 添加到 PATH：`C:\src\flutter\bin`

```bash
flutter doctor --android-licenses
```

---

## 二、项目配置与运行

### 2.1 获取依赖

```bash
cd E:\录音卡项目
flutter pub get
```

### 2.2 连接 Android 设备

#### 方法 1: USB 调试
1. 手机开启开发者模式（设置 → 关于手机 → 点击版本号 7 次）
2. 进入开发者选项 → 开启 USB 调试
3. USB 连接电脑
4. 确认 PCBAUSB 调试弹窗

#### 方法 2: WiFi 调试（Android 11+）
1. 手机设置 → 开发者选项 → 无线调试 → 开启
2. 使用配对码配对 PC

### 2.3 检查设备连接

```bash
flutter devices
adb devices
```

### 2.4 运行 App

```bash
flutter run
```

如果看到 `Installing build/app/outputs/flutter-apk/app.apk...` 表示正在安装到设备。

---

## 三、打包 Release APK

### 3.1 快速打包（未签名，仅用于测试）

```bash
flutter build apk --release
```

生成的 APK 位于：
```
E:\录音卡项目\build\app\outputs\flutter-apk\app-release.apk
```

可以直接安装到任何 Android 设备：
```bash
adb install build/app/outputs/flutter-apk/app-release.apk
```

### 3.2 正式打包（签名，用于发布）

#### Step 1: 生成密钥库

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

按提示输入密码和信息，将生成的 `.jks` 文件保存到 `android/app/` 目录下。

#### Step 2: 创建 key.properties

在 `android/` 目录下创建文件 `key.properties`：

```properties
storePassword=<你的密钥库密码>
keyPassword=<你的密钥别名密码>
keyAlias=upload
storeFile=app/upload-keystore.jks
```

⚠️ **注意**：不要将 `key.properties` 提交到 Git！将其加入 `.gitignore`。

#### Step 3: 修改 `android/app/build.gradle.kts`

```kotlin
import java.util.Properties

fun loadProperties(): Properties {
    val props = Properties()
    val file = File(rootDir, "key.properties")
    if (file.exists()) {
        props.load(FileInputStream(file))
    }
    return props
}

val keystoreProps = loadProperties()

android {
    namespace = "com.example.recordpen_app"
    compileSdk = 35  // 根据实际需求调整

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.example.recordpen_app"
        minSdk = 21  // Flutter 默认最低 API 21
        targetSdk = 35
        versionCode = 1
        versionName = "1.0.0"
    }

    signingConfigs {
        create("release") {
            if (keystoreProps.containsKey("storeFile")) {
                storeFile = file(keystoreProps["storeFile"] as String)
                storePassword = keystoreProps["storePassword"] as String
                keyAlias = keystoreProps["keyAlias"] as String
                keyPassword = keystoreProps["keyPassword"] as String
            }
        }
    }

    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true  // 开启代码混淆
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.12.0")
    implementation("androidx.appcompat:appcompat:1.6.1")
    implementation("com.google.android.material:material:1.11.0")
    testImplementation("junit:junit:4.13.2")
    androidTestImplementation("androidx.test.ext:junit:1.1.5")
    androidTestImplementation("androidx.test.espresso:espresso-core:3.5.1")
}
```

#### Step 4: 创建 `proguard-rules.pro`

在 `android/app/` 目录下创建 `proguard-rules.pro`：

```proguard
# Flutter
-keep class io.flutter.** { *; }
-keep enum io.flutter.plugin.common.** { *; }

# BLE 蓝牙通信（flutter_blue_plus）
-keep class com.facebook.react.bridge.** { *; }

# 保留协议相关类
-keep class com.example.recordpen_app.** { *; }
```

#### Step 5: 执行打包

```bash
cd E:\录音卡项目
flutter build apk --release
```

成功的输出：
```
Building with Flutter for release...
Running Gradle task 'assembleRelease'...
Built build\app\outputs\flutter-apk\app-release.apk (xxMB)
```

---

## 四、安装与测试

### 4.1 通过 USB 安装

```bash
adb install build/app/outputs/flutter-apk/app-release.apk
```

### 4.2 通过 Wi-Fi 安装

如果手机和 PC 在同一局域网：

```bash
# 安装到第一个可用设备
adb -e install build/app/outputs/flutter-apk/app-release.apk
```

### 4.3 手动传输安装

将 APK 文件复制到手机，通过手机文件管理器打开安装（需在设置中允许"未知来源"应用安装）。

---

## 五、常见打包报错及解决方案

### 错误 1: `cmdline-tools not found`

**原因**: Android SDK Command-line Tools 未安装或路径错误

**解决**:
```bash
# Android Studio → Tools → SDK Manager → SDK Tools
# 勾选 "Android SDK Command-line Tools"
# Apply → OK

# 确认 ANDROID_HOME 环境变量正确
echo %ANDROID_HOME%
```

### 错误 2: `Gradle build failed`

**原因**: Gradle 版本不匹配或缓存问题

**解决**:
```bash
# 清除缓存
flutter clean
flutter pub get

# 更新 Gradle Wrapper
cd android
./gradlew wrapper --gradle-version 8.5
cd ..

# 重新构建
flutter build apk --release
```

### 错误 3: `Keystore was tampered with, or password was invalid`

**原因**: 密钥库密码错误或密钥损坏

**解决**:
1. 确认 `key.properties` 中的密码与生成密钥时设置的一致
2. 如果忘记密码，需重新生成密钥库

### 错误 4: `No signatures computed by signing config`

**原因**: signingConfig 配置不正确

**解决**: 检查 `android/app/build.gradle.kts` 中的 `signingConfigs.release.storeFile` 路径是否正确（相对路径从 `android/` 目录算起）。

### 错误 5: `SDK location not found`

**原因**: `local.properties` 文件中缺少 `sdk.dir`

**解决**: 在 `android/local.properties` 中添加：
```properties
sdk.dir=C:/Users/Administrator/AppData/Local/Android/Sdk
flutter.sdk=C:/src/flutter
```

### 错误 6: Flutter Blue Plus 蓝牙权限问题

**症状**: 扫描不到设备或连接失败

**解决**:
1. 确认 `AndroidManifest.xml` 中所有蓝牙相关权限已声明
2. Android 12+ 需要在运行时申请权限（代码中已通过 `permission_handler` 处理）
3. Android 12+ 蓝牙扫描需要定位权限

---

## 六、真机安装测试清单

### 测试步骤

1. **蓝牙权限授权**
   - 首次启动 App 后，在手机设置中找到该应用
   - 授予"位置信息"、"蓝牙"、"存储"权限

2. **BLE 扫描测试**
   - 打开录音笔电源
   - 点击 App "搜索设备" 按钮
   - 确认能发现设备名称含 "Xnote" 或 "RecordPen" 的设备

3. **连接测试**
   - 点击设备卡片
   - 检查顶部状态栏是否显示"已连接到..."

4. **设备信息测试**
   - 自动弹出设备电量、存储空间等信息
   - 刷新按钮应能重新获取数据

5. **录音控制测试**
   - 点击 "开始录音" — 录音笔应开始录制
   - 点击 "暂停" / "恢复" — 确认中间状态切换
   - 点击 "停止" — 录音结束并生成文件名

6. **文件管理测试**
   - 进入文件列表页
   - 确认能看到刚才录制的文件
   - 尝试删除一个文件

7. **设置测试**
   - 声控开关、降噪等级滑块等设置项
   - 确认发送指令后设备有反馈

---

## 七、分发 APK

### 方案 1: 直接分享 APK 文件

用户可将 `app-release.apk` 通过微信/QQ/邮件分享给客户。

### 方案 2: 上传到应用分发平台

- Fir.ai (fir.im)
-蒲公英 (pgyer.com)
-腾讯应用宝

上传后生成下载二维码，客户扫码即可安装。

---

## 八、常见问题 FAQ

**Q: 为什么不能直接通过 Google Play 发布？**

A: Google Play 要求使用 AAB 格式且需要 Apple Developer 账号类似的 Google Console 账号。如需上架，可执行：
```bash
flutter build appbundle --release
```
生成 `.aab` 文件后上传到 Google Play Console。

**Q: iOS 版本何时支持？**

A: 当前 V1 仅支持 Android。iOS 需要 Xcode、Apple 开发者账号，代码需做少量适配（如权限处理）。计划 V3 推出跨端 iOS 版本。

**Q: 如何自定义 App 图标和名称？**

A: 使用 `flutter_launcher_icons` 插件：
1. 在 `pubspec.yaml` 添加依赖
2. 准备 1024x1024 的图标 PNG
3. 运行 `flutter pub run flutter_launcher_icons`

**Q: 如何隐藏 debug banner？**

A: 已在 `main.dart` 中设置 `debugShowCheckedModeBanner: false`。

---

祝打包顺利！如有问题请随时联系反馈。
