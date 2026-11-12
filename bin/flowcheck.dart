import 'dart:io';

import 'package:flowcheck/src/cli/cli.dart';

Future<void> main(List<String> args) async => exit(await FlowcheckCli().run(args));
