import 'dart:io';

import 'commands/command.dart';
import 'commands/devices_command.dart';
import 'commands/init_command.dart';
import 'commands/run_command.dart';
import 'commands/validate_command.dart';
import 'commands/schema_command.dart';

/// `dart run flowcheck <command>`
class FlowcheckCli {
  final List<CliCommand> commands = [
    RunCommand(),
    DevicesCommand(),
    InitCommand(),
    ValidateCommand(),
    SchemaCommand()
  ];

  Future<int> run(List<String> args) async {
    if (args.isEmpty ||
        args.first == '-h' ||
        args.first == '--help' ||
        args.first == 'help') {
      _help();
      return args.isEmpty ? 64 : 0;
    }
    final cmd = commands.where((c) => c.name == args.first).firstOrNull;
    if (cmd == null) {
      stderr.writeln('unknown command "${args.first}"\n');
      _help();
      return 64;
    }
    try {
      return await cmd.run(args.skip(1).toList());
    } on UsageException catch (e) {
      stderr.writeln('${e.message}\n\n${cmd.usage}');
      return 64;
    } on FormatException catch (e) {
      stderr.writeln(e.message);
      return 65;
    } on FileSystemException catch (e) {
      stderr.writeln('File operation failed: ${e.message} ${e.path ?? ''}');
      return 74;
    } on StateError catch (e) {
      stderr.writeln(e.message);
      return 1;
    }
  }

  void _help() {
    stdout.writeln(
        'flowcheck: drive your real Flutter app through a JSON flow and check every screen.\n');
    for (final c in commands) {
      stdout.writeln('  ${c.name.padRight(10)} ${c.summary}');
    }
    stdout.writeln(
        '\nRun "dart run flowcheck <command> --help" for its options.');
  }
}
