/// Something wrong found on screen or while running a step.
class Problem {
  Problem(this.kind, this.message, {this.widget, this.where, this.variant});

  /// overflow | exception | image_error | image_missing | clipped_text | small_tap_target | slow_step
  final String kind;
  final String message;

  /// The widget that caused it, when known.
  final String? widget;

  /// Position on screen (logical pixels), when known.
  final (double, double, double, double)? where;

  /// The screen variant it was seen at, e.g. "360×640" or "text ×1.3".
  final String? variant;

  /// For missing_plugin: the channel that had no implementation.
  String? channel;

  /// Filled by the runner from the flow's `fail_on`.
  bool fails = false;

  Problem withVariant(String v) => Problem(kind, message, widget: widget, where: where, variant: v);

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'message': message,
        'fails': fails,
        if (widget != null) 'widget': widget,
        if (where != null) 'where': [where!.$1, where!.$2, where!.$3, where!.$4],
        if (variant != null) 'variant': variant,
      };
}
