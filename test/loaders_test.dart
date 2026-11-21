import 'package:flowcheck/src/engine/loaders.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('indeterminate Material indicators count as loading', () {
    expect(isLoaderWidget(const LinearProgressIndicator()), isTrue);
    expect(isLoaderWidget(const CircularProgressIndicator()), isTrue);
  });

  test('fixed level bars do not count as loading', () {
    for (final value in [0.0, 0.5, 1.0]) {
      expect(isLoaderWidget(LinearProgressIndicator(value: value)), isFalse);
      expect(isLoaderWidget(CircularProgressIndicator(value: value)), isFalse);
    }
  });

  test('Cupertino activity counts as loading', () {
    expect(isLoaderWidget(const CupertinoActivityIndicator()), isTrue);
  });

  test('explicit loader types can opt determinate indicators in', () {
    expect(isLoaderWidget(const LinearProgressIndicator(value: 0.5),
        extraTypes: {'LinearProgressIndicator'}), isTrue);
  });

  test('ignore types wins over default and explicit loader types', () {
    expect(isLoaderWidget(const LinearProgressIndicator(),
        extraTypes: {'LinearProgressIndicator'},
        ignore: {'LinearProgressIndicator'}), isFalse);
  });
}
