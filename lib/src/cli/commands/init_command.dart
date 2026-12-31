import 'dart:convert';
import 'dart:io';

import '../../model/flow.dart';
import '../run_printer.dart' show Term;
import 'command.dart';
import 'schema_command.dart';

class InitCommand implements CliCommand {
  @override
  String get name => 'init';
  @override
  String get summary => 'create flowcheck/ with an example flow and the JSON schema';
  @override
  String get usage => 'usage: dart run flowcheck init';

  @override
  Future<int> run(List<String> args) async {
    final term = Term.pick();
    final ok = term.ansi ? '${term.green('✓')} ' : '';
    final dir = Directory('flowcheck')..createSync(recursive: true);
    final example = File('${dir.path}/login.json');
    if (!example.existsSync()) {
      example.writeAsStringSync(const JsonEncoder.withIndent('  ').convert({
        r'$schema': './flowcheck.schema.json',
        'name': 'login',
        'description': 'Sign in and land on the home screen',
        'vars': {'email': 'test@example.com'},
        'steps': [
          {'expect': 'Sign in'},
          {'enter_text': 'Email', 'value': r'${email}'},
          {'enter_text': 'Password', 'value': r'${env.APP_PASSWORD}'},
          {'tap': 'Sign in'},
          {'expect': {'text_contains': 'Welcome'}, 'note': 'a success message shows (snackbars and toasts: match them by their text)'},
          {'expect': 'Home'},
          {'check': 'screen', 'sizes': [[360, 640], [430, 932]], 'text_scales': [1.3]},
          {'explore': 'screen', 'max': 10},
        ],
      }));
      stdout.writeln('$ok${term.bold('created')} ${example.path}');
    }
    File('${dir.path}/flowcheck.schema.json').writeAsStringSync(SchemaCommand.schema());
    stdout.writeln('$ok${term.bold('created')} ${dir.path}/flowcheck.schema.json (VS Code / Android Studio autocomplete)');
    final gi = File('.gitignore');
    final lines = gi.existsSync() ? gi.readAsLinesSync() : <String>[];
    final add = ['flowcheck_report/', 'integration_test/flowcheck_generated_test.dart', 'test_driver/flowcheck_driver.dart'].where((l) => !lines.contains(l)).toList();
    if (add.isNotEmpty) gi.writeAsStringSync('${lines.join('\n')}\n# flowcheck\n${add.join('\n')}\n');
    stdout.writeln(term.dim('\nnext: dart run flowcheck run flowcheck/login.json -d <device>'));
    stdout.writeln(term.dim('actions: ${FlowParser.actions.join(', ')}'));
    return 0;
  }
}
