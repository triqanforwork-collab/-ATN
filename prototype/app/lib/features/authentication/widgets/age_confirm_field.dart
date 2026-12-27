import 'package:flutter/material.dart';

/// Ô tự xác nhận độ tuổi, bắt buộc tích khi tạo tài khoản (FR-AUTH-13). Không
/// hỏi ngày sinh vì ứng dụng không dùng vào việc gì.
class AgeConfirmField extends FormField<bool> {
  AgeConfirmField({super.key, super.enabled})
    : super(
        initialValue: false,
        // Tích xong thì câu báo lỗi tắt ngay, không chờ bấm nút lần nữa.
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: (checked) =>
            checked! ? null : 'Bạn cần xác nhận để tạo tài khoản.',
        builder: (field) {
          final theme = Theme.of(field.context);
          return Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              value: field.value,
              onChanged: field.widget.enabled ? field.didChange : null,
              isError: field.hasError,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              horizontalTitleGap: 4,
              title: Text(
                'Tôi từ đủ 16 tuổi, hoặc cha mẹ/người giám hộ đã đồng ý',
                style: theme.textTheme.bodyMedium,
              ),
              subtitle: field.hasError
                  ? Text(
                      field.errorText!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    )
                  : null,
            ),
          );
        },
      );
}
