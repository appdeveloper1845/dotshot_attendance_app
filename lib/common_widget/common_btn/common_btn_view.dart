import 'package:flutter/material.dart';
import '../../core/widgets/app_button.dart';


class CommonBtnView {
  static Widget commonBtnView({
    required VoidCallback? onPressed,
    required String name,
    double? width,
    double? height,
    bool isLoading = false,

  }) {
    return AppButton(
      onPressed: onPressed,
      text: name,
      width: width,
      height: height ?? 48,
      isLoading: isLoading,
    );
  }
}