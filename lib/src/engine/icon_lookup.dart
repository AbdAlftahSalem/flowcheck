import 'package:flutter/material.dart';

import '../model/icon_names.dart';

/// The icon behind a flow's name. Kept next to the engine because [IconData]
/// needs Flutter; `model/icon_names.dart` holds the names the parser checks.
const _icons = <String, IconData>{
  'account_circle': Icons.account_circle,
  'add': Icons.add,
  'arrow_back': Icons.arrow_back,
  'arrow_drop_down': Icons.arrow_drop_down,
  'arrow_forward': Icons.arrow_forward,
  'calendar_today': Icons.calendar_today,
  'camera': Icons.camera_alt,
  'camera_alt': Icons.camera_alt,
  'cancel': Icons.cancel,
  'check': Icons.check,
  'check_circle': Icons.check_circle,
  'chevron_left': Icons.chevron_left,
  'chevron_right': Icons.chevron_right,
  'close': Icons.close,
  'delete': Icons.delete,
  'download': Icons.download,
  'edit': Icons.edit,
  'error': Icons.error,
  'expand_less': Icons.expand_less,
  'expand_more': Icons.expand_more,
  'favorite': Icons.favorite,
  'filter_list': Icons.filter_list,
  'grid_view': Icons.grid_view,
  'home': Icons.home,
  'info': Icons.info,
  'list': Icons.list,
  'location_on': Icons.location_on,
  'lock': Icons.lock,
  'login': Icons.login,
  'logout': Icons.logout,
  'mail': Icons.mail,
  'menu': Icons.menu,
  'mic': Icons.mic,
  'more_horiz': Icons.more_horiz,
  'more_vert': Icons.more_vert,
  'notifications': Icons.notifications,
  'pause': Icons.pause,
  'person': Icons.person,
  'phone': Icons.phone,
  'photo_camera': Icons.photo_camera,
  'play_arrow': Icons.play_arrow,
  'refresh': Icons.refresh,
  'remove': Icons.remove,
  'save': Icons.save,
  'search': Icons.search,
  'send': Icons.send,
  'settings': Icons.settings,
  'share': Icons.share,
  'shopping_cart': Icons.shopping_cart,
  'star': Icons.star,
  'upload': Icons.upload,
  'visibility': Icons.visibility,
  'visibility_off': Icons.visibility_off,
  'warning': Icons.warning,
};

/// The icon for a flow's name, or null when the name is not one of ours.
IconData? iconByName(String name) => _icons[name];

/// The flow name of an [IconData], or null when it is not one of ours.
String? iconNameOf(IconData data) {
  for (final e in _icons.entries) {
    if (e.value == data) return e.key;
  }
  return null;
}

/// Every name [iconByName] knows; a test keeps this equal to
/// [flowcheckIconNames].
Set<String> get iconLookupNames => _icons.keys.toSet();
