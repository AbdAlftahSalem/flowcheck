import 'dart:io';

import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

/// Stands in for the camera and the gallery: returns the flow's fixture image
/// (or nothing, for "cancel") and notes each call for the report.
class FakeImagePicker extends ImagePickerPlatform {
  FakeImagePicker(this._file, {required this.onCall});

  /// Null = the user backed out.
  String? Function() _file;
  final void Function(String what) onCall;

  set file(String? Function() f) => _file = f;

  XFile? _one(ImageSource source, String kind) {
    final f = _file();
    onCall('$kind from ${source == ImageSource.camera ? 'camera' : 'gallery'}${f == null ? ' (cancelled)' : ''}');
    return f == null ? null : XFile(f, name: f.split(Platform.pathSeparator).last, mimeType: 'image/jpeg');
  }

  @override
  Future<XFile?> getImageFromSource({required ImageSource source, ImagePickerOptions options = const ImagePickerOptions()}) async =>
      _one(source, 'image');

  @override
  Future<XFile?> getImage({required ImageSource source, double? maxWidth, double? maxHeight, int? imageQuality, CameraDevice preferredCameraDevice = CameraDevice.rear}) async =>
      _one(source, 'image');

  @override
  Future<List<XFile>> getMultiImageWithOptions({MultiImagePickerOptions options = const MultiImagePickerOptions()}) async {
    final f = _one(ImageSource.gallery, 'images');
    return f == null ? const [] : [f];
  }

  @override
  Future<List<XFile>?> getMultiImage({double? maxWidth, double? maxHeight, int? imageQuality}) async {
    final f = _one(ImageSource.gallery, 'images');
    return f == null ? null : [f];
  }

  @override
  Future<List<XFile>> getMedia({required MediaOptions options}) async {
    final f = _one(ImageSource.gallery, 'media');
    return f == null ? const [] : [f];
  }

  @override
  Future<XFile?> getVideo({required ImageSource source, CameraDevice preferredCameraDevice = CameraDevice.rear, Duration? maxDuration}) async {
    onCall('video from ${source.name} (no video fixture, returned nothing)');
    return null;
  }

  @override
  Future<LostDataResponse> getLostData() async => LostDataResponse.empty();

  @override
  bool supportsImageSource(ImageSource source) => true;
}
