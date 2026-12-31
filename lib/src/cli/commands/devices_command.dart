import 'dart:convert';
import 'dart:io';

import '../device_picker.dart';
import '../run_printer.dart';
import 'command.dart';

class DevicesCommand implements CliCommand {
  @override
  String get name => 'devices';
  @override
  String get summary => 'list connected devices and available emulators';
  @override
  String get usage => '''usage: dart run flowcheck devices [options]

  --json    print discovered devices and emulators as JSON''';

  @override
  Future<int> run(List<String> raw) async {
    final a = Args(raw, flags: {'json', 'help'}, short: {'-h': 'help'});
    if (a.flag('help')) {
      stdout.writeln(usage);
      return 0;
    }
    final targets = await DevicePicker.discover();
    if (a.flag('json')) {
      stdout.writeln(const JsonEncoder.withIndent('  ').convert([for (final d in targets) d.toJson()]));
      return 0;
    }
    final term = Term.pick();
    final what = '${targets.length} target${targets.length == 1 ? '' : 's'} found';
    stdout.writeln(term.ansi ? '${term.accent('◆ flowcheck')}  ${term.dim(what)}' : 'flowcheck · $what');
    stdout.writeln('');
    for (final line in DevicePicker.formatTable(targets, term: term)) {
      stdout.writeln(line);
    }
    if (targets.isNotEmpty) {
      stdout.writeln('');
      stdout.writeln(term.dim('  run with: dart run flowcheck run <flow.json> -d <id>   (or omit -d / pass --pick to choose interactively)'));
    }
    return 0;
  }
}
