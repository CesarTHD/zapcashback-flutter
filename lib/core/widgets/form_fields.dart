import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../format/formatters.dart';

/// Campo de data no formato da API (`yyyy-MM-dd`), com seletor de calendário.
class DateField extends StatelessWidget {
  const DateField(
      {super.key, required this.label, required this.value, required this.onChanged, this.enabled = true, this.required = false});

  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool enabled;
  final bool required;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.isNotEmpty;
    return InkWell(
      onTap: enabled ? () => _pick(context) : null,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        isEmpty: !hasValue,
        decoration: InputDecoration(
          labelText: label,
          enabled: enabled,
          suffixIcon: hasValue && !required && enabled
              ? IconButton(tooltip: 'Limpar', icon: const Icon(Icons.close, size: 18), onPressed: () => onChanged(null))
              : const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(hasValue ? brDate(value) : '', style: const TextStyle(fontSize: 15)),
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final initial = parseApiDate(value) ?? saoPauloToday();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (picked != null) onChanged(apiDate(picked));
  }
}

/// Campo de texto padrão com rótulo.
class LabeledTextField extends StatelessWidget {
  const LabeledTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.onChanged,
    this.onSubmitted,
    this.digitsOnly = false,
    this.keyboardType,
    this.maxLength,
    this.maxLines = 1,
    this.enabled = true,
    this.validator,
    this.prefixIcon,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool digitsOnly;
  final TextInputType? keyboardType;
  final int? maxLength;
  final int maxLines;
  final bool enabled;
  final FormFieldValidator<String>? validator;
  final IconData? prefixIcon;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      validator: validator,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: keyboardType ?? (digitsOnly ? TextInputType.number : null),
      inputFormatters: [
        if (digitsOnly) FilteringTextInputFormatter.digitsOnly,
        if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
      ],
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
        alignLabelWithHint: maxLines > 1,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
      ),
    );
  }
}

/// Lista suspensa simples com rótulo.
class LabeledDropdown<T> extends StatelessWidget {
  const LabeledDropdown({super.key, required this.label, required this.value, required this.items, required this.onChanged});

  final String label;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [for (final (key, text) in items) DropdownMenuItem<T>(value: key, child: Text(text, overflow: TextOverflow.ellipsis))],
      onChanged: (selected) {
        if (selected is T) onChanged(selected);
      },
    );
  }
}
