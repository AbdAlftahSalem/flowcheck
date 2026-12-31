import 'dart:io';

import '../../model/flow.dart';
import '../flow_files.dart';
import '../run_printer.dart' show Term;
import 'command.dart';

class ValidateCommand implements CliCommand {
  @override
  String get name => 'validate';
  @override
  String get summary => 'check flow files for mistakes without running the app';
  @override
  String get usage => 'usage: dart run flowcheck validate <flow.json>...';

  @override
  Future<int> run(List<String> args) async {
    if (args.isEmpty) throw UsageException('which flow files?');
    final term = Term.pick();
    var bad = 0;
    for (final p in args) {
      try {
        final flow = UiFlow.parse(FlowFiles.load(p));
        final check = term.ansi ? term.green('✓') : '✓';
        stdout.writeln('$check $p · "${flow.name}" · ${_count(flow.steps)} steps');
      } on FormatException catch (e) {
        bad++;
        stderr.writeln(term.ansi ? term.red('✗ ${e.message}') : '✗ ${e.message}');
      }
    }
    return bad == 0 ? 0 : 65;
  }

  int _count(List steps) => steps.fold<int>(0, (n, s) => n + 1 + _count(s.children) + _count(s.elseChildren));
}
