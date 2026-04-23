// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:tevent_app/core/utils/validators.dart';

void main() {
  test('Email validation works', () {
    expect(Validators.validateEmail('invalid-email'), isNotNull);
    expect(Validators.validateEmail('hello@tevent.com'), isNull);
  });

  test('Password validation works', () {
    expect(Validators.validatePassword('123'), isNotNull);
    expect(Validators.validatePassword('123456'), isNull);
  });

  test('Confirm password validation works', () {
    expect(
      Validators.validateConfirmPassword('abcdef', '123456'),
      isNotNull,
    );
    expect(Validators.validateConfirmPassword('123456', '123456'), isNull);
  });
}
