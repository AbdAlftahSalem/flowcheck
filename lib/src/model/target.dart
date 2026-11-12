/// How a step points at a widget on screen.
///
/// In JSON a target is either a plain string (the visible text) or an object:
///   {"key": "login_btn"}            a ValueKey<String>
///   {"text": "Sign in"}             exact visible text
///   {"text_contains": "Sign"}       part of the text
///   {"label": "Back"}               semantics label or tooltip
///   {"type": "FloatingActionButton"} widget type name
///   {"icon": "add"}                 Icons.<name> (Material icons)
///   + "index": 2                    the 3rd match (default 0)
class Target {
  const Target({this.key, this.text, this.textContains, this.label, this.type, this.icon, this.index = 0});

  final String? key;
  final String? text;
  final String? textContains;
  final String? label;
  final String? type;
  final String? icon;
  final int index;

  static const none = Target();

  bool get isEmpty => key == null && text == null && textContains == null && label == null && type == null && icon == null;

  /// The words a person would use to find it (used to find a field by the label above it).
  String? get words => text ?? textContains ?? label;

  factory Target.parse(Object? v) {
    if (v == null) return none;
    if (v is String) return Target(text: v);
    if (v is Map) {
      return Target(
        key: v['key'] as String?,
        text: v['text'] as String?,
        textContains: v['text_contains'] as String?,
        label: v['label'] as String?,
        type: v['type'] as String?,
        icon: v['icon'] as String?,
        index: (v['index'] as num?)?.toInt() ?? 0,
      );
    }
    throw FormatException('a target is a string or an object, got: $v');
  }

  @override
  String toString() => [
        if (key != null) 'key=$key',
        if (text != null) '"$text"',
        if (textContains != null) '~"$textContains"',
        if (label != null) 'label="$label"',
        if (type != null) type!,
        if (icon != null) 'icon:$icon',
        if (index != 0) '#$index',
      ].join(' ');
}
