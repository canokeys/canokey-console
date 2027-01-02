import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/widgets/field_validator.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class FormValidator {
  final _errors = <String, String>{};
  final formKey = GlobalKey<FormState>();
  final _validators = <String, dynamic>{};
  final _controllers = <String, TextEditingController>{};

  void addField<T>(
    String name, {
    bool required = false,
    List<FieldValidatorRule<T>> validators = const [],
    TextEditingController? controller,
  }) {
    if (controller != null) _controllers[name] = controller;
    _validators[name] = (T? value) {
      final error = _errors[name];
      if (error != null) return error;
      if (required && (value == null || value.toString().isEmpty)) {
        return S.of(Get.context!).oathRequired;
      }
      for (final validator in validators) {
        final message = validator.validate(value, required, getData());
        if (message != null) return message;
      }
      return null;
    };
  }

  MyFieldValidator<T>? getValidator<T>(String name) =>
      _validators[name] as MyFieldValidator<T>?;

  TextEditingController? getController(String name) => _controllers[name];

  bool validateForm({bool clear = false}) {
    if (clear) _errors.clear();
    return formKey.currentState?.validate() ?? false;
  }

  Map<String, dynamic> getData() => {
    for (final entry in _controllers.entries) entry.key: entry.value.text,
  };

  void addError(String key, String error) => _errors[key] = error;

  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    _validators.clear();
    _errors.clear();
  }
}
