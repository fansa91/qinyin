// 测试环境的 path_provider 桩：默认实现依赖平台通道，在纯 dart 测试
// 里会抛 MissingPluginException。所有用到 getTemporaryDirectory 的
// 逻辑（下载暂存/撤销）都需要它可用，否则测的就不是真实分支了。
//
// 两个包是 path_provider 的传递依赖：只在测试里替换平台实现，不把它
// 们升级为 direct 依赖（生产代码一行没用到，写进 pubspec 只是噪音）。
// ignore_for_file: depend_on_referenced_packages
import 'dart:io';

import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class TestPathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  TestPathProvider(this.root);
  final String root;

  @override
  Future<String?> getTemporaryPath() async => root;

  @override
  Future<String?> getApplicationSupportPath() async => root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;

  @override
  Future<String?> getApplicationCachePath() async => root;

  @override
  Future<String?> getExternalStoragePath() async => root;

  @override
  Future<List<String>?> getExternalCachePaths() async => [root];

  @override
  Future<List<String>?> getExternalStoragePaths({
    StorageDirectory? type,
  }) async =>
      [root];

  @override
  Future<String?> getDownloadsPath() async => root;
}

/// 装一个临时目录桩，返回该目录（测试结束自动清理由调用方 addTearDown）。
Future<Directory> installTempPathProvider(String prefix) async {
  final dir = await Directory.systemTemp.createTemp(prefix);
  PathProviderPlatform.instance = TestPathProvider(dir.path);
  return dir;
}
