import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'device_settings.dart';
import 'fake_image_picker.dart';
import 'plugin_channels.dart';

/// The fake phone around the app: camera, gallery, permissions, location and
/// any plugin channel answer what the flow says, and every call is logged on
/// the step that caused it.
class DeviceSim {
  DeviceSim(this.tester, DeviceSettings? initial, {this.real = false})
      : _s = initial ?? DeviceSettings();

  final WidgetTester tester;
  final bool real;
  DeviceSettings _s;
  String? _imagePath;
  final List<String> _log = [];
  PluginChannels? _channels;
  ImagePickerPlatform? _realPicker;
  bool _installed = false;

  DeviceSettings get settings => _s;

  /// What the device was asked since the last call (for the step report).
  List<String> takeLog() {
    final out = List<String>.of(_log);
    _log.clear();
    return out;
  }

  Future<void> install() async {
    if (_installed) {
      _channels?.apply();
      await _applyPicker();
      return;
    }
    _installed = true;
    if (real) return;
    _channels = PluginChannels(() => _s, onCall: _log.add)..apply();
    await _applyPicker();
  }

  Future<void> change(DeviceSettings over) async {
    if (real) throw StateError('set_device requires simulated device_mode');
    _s = _s.merge(over);
    _channels?.apply();
    await _applyPicker();
  }

  Future<void> _applyPicker() async {
    if (!_s.touchesPicker) return;
    final bytes = _s.image;
    if (bytes != null) {
      _imagePath = await tester.runAsync(() async {
        final f = File(
            '${Directory.systemTemp.path}/flowcheck_pick_${DateTime.now().microsecondsSinceEpoch}.jpg');
        await f.writeAsBytes(bytes);
        return f.path;
      });
    }
    if (_realPicker == null &&
        ImagePickerPlatform.instance is! FakeImagePicker) {
      _realPicker = ImagePickerPlatform.instance;
    }
    ImagePickerPlatform.instance = FakeImagePicker(
        () => _s.imageCancel ? null : _imagePath,
        onCall: _log.add);
  }

  /// From now on answer [channel] with null (no-op) so its later calls do not throw.
  void stubChannel(String channel) {
    if (real) return;
    _channels?.stub(channel);
    _log.add(
        'plugin $channel has no implementation here; its next calls answer null');
  }

  void dispose() {
    _installed = false;
    _channels?.dispose();
    final real = _realPicker;
    if (real != null) ImagePickerPlatform.instance = real;
  }
}
