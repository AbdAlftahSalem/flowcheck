import 'dart:convert';

/// What the fake device answers when the app asks for the camera, gallery,
/// permissions or location. Set in the flow's "device" block, changed mid-flow
/// with {"set_device": {...}}.
///
/// ```json
/// "device": {
///   "permissions": "grant",              // or "deny", "deny_forever", or per permission:
///   "permissions": {"camera": "grant", "microphone": "deny"},
///   "image": "flowcheck/fixtures/cow.jpg", // what camera and gallery return ("cancel" = user backed out)
///   "location": {"lat": 31.5, "lng": 34.46},
///   "channels": {"my.plugin/channel": {"getBattery": 87}}
/// }
/// ```
class DeviceSettings {
  DeviceSettings({
    this.permissions = const {},
    this.defaultPermission,
    this.image,
    this.imageCancel = false,
    this.audio,
    this.audioName,
    this.location,
    this.channels = const {},
  });

  /// Per permission: camera → granted.
  final Map<String, PermissionAnswer> permissions;

  /// For permissions not named in [permissions]. Null = leave the plugin alone.
  final PermissionAnswer? defaultPermission;

  /// The picked image's bytes (the CLI inlines the file so it also works on a phone).
  final List<int>? image;

  /// The picker returns nothing, as if the user closed it.
  final bool imageCancel;

  /// Audio bytes returned when the app records from the fake microphone.
  /// Null: a tiny valid silent WAV file is generated automatically.
  final List<int>? audio;

  /// Optional filename/extension for [audio] (defaults to .wav).
  final String? audioName;

  final ({double lat, double lng})? location;

  /// Any other plugin: channel → method → value it answers.
  final Map<String, Map<String, Object?>> channels;

  bool get touchesPermissions => defaultPermission != null || permissions.isNotEmpty;
  bool get touchesPicker => image != null || imageCancel;
  bool get touchesAudio => audio != null || permissions.containsKey('microphone') || defaultPermission != null;

  PermissionAnswer answerFor(String permission) => permissions[permission] ?? defaultPermission ?? PermissionAnswer.grant;

  static DeviceSettings? parse(Object? j) {
    if (j is! Map) return null;
    final perms = <String, PermissionAnswer>{};
    PermissionAnswer? all;
    final p = j['permissions'];
    if (p is String) all = PermissionAnswer.parse(p);
    if (p is Map) {
      p.forEach((k, v) {
        if (k == '*') {
          all = PermissionAnswer.parse('$v');
        } else {
          perms['$k'] = PermissionAnswer.parse('$v');
        }
      });
    }
    final img = j['image'];
    final aud = j['audio'];
    final loc = j['location'];
    return DeviceSettings(
      permissions: perms,
      defaultPermission: all,
      image: img is Map && img['base64'] is String ? _b64(img['base64'] as String) : null,
      imageCancel: img == 'cancel' || img == false,
      audio: aud is Map && aud['base64'] is String ? _b64(aud['base64'] as String) : null,
      audioName: aud is Map && aud['name'] is String ? aud['name'] as String : null,
      location: loc is Map ? (lat: (loc['lat'] as num).toDouble(), lng: (loc['lng'] as num).toDouble()) : null,
      channels: {
        if (j['channels'] is Map)
          for (final e in (j['channels'] as Map).entries) '${e.key}': Map<String, Object?>.from(e.value as Map),
      },
    );
  }

  /// [over] wins where it says something.
  DeviceSettings merge(DeviceSettings over) => DeviceSettings(
        permissions: {...permissions, ...over.permissions},
        defaultPermission: over.defaultPermission ?? defaultPermission,
        image: over.touchesPicker ? over.image : image,
        imageCancel: over.touchesPicker ? over.imageCancel : imageCancel,
        audio: over.audio ?? audio,
        audioName: over.audioName ?? audioName,
        location: over.location ?? location,
        channels: {...channels, ...over.channels},
      );
}

List<int> _b64(String s) => base64Decode(s);

enum PermissionAnswer {
  grant(1),
  deny(0),
  denyForever(4),
  limited(3),
  restricted(2);

  const PermissionAnswer(this.code);

  /// permission_handler's PermissionStatus index.
  final int code;

  static PermissionAnswer parse(String s) => switch (s.toLowerCase()) {
        'grant' || 'granted' || 'allow' || 'yes' => grant,
        'deny_forever' || 'permanently_denied' || 'never' => denyForever,
        'limited' => limited,
        'restricted' => restricted,
        _ => deny,
      };
}
