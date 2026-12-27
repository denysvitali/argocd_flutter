import 'dart:convert';

import 'package:argocd_flutter/core/api/operation.dart';
import 'package:argocd_flutter/core/services/app_controller.dart';
import 'package:argocd_flutter/core/utils/json_parsing.dart';
import 'package:argocd_flutter/ui/design_tokens.dart';
import 'package:argocd_flutter/ui/shared_widgets.dart';
import 'package:flutter/material.dart';

import 'tool_actions.dart';
import 'tool_forms.dart';

class ToolEditor extends StatefulWidget {
  const ToolEditor({
    super.key,
    required this.form,
    required this.call,
    required this.target,
    required this.controller,
    required this.onResult,
  });
  final ToolForm? form;
  final ApiCall call;
  final String target;
  final AppController controller;
  final void Function(ApiCall, Json) onResult;
  @override
  State<ToolEditor> createState() => _ToolEditorState();
}

class _ToolEditorState extends State<ToolEditor> {
  final key = GlobalKey<FormState>();
  final values = <String, dynamic>{};
  bool busy = false;
  String? error;
  Op get op => widget.call.op;
  String? validate(String id, Field field, String? text) {
    final value = field.kind == InputKind.secret
        ? text ?? ''
        : text?.trim() ?? '';
    if (value.isEmpty) {
      values.remove(id);
      return field.optional ? null : 'Enter ${field.label.toLowerCase()}';
    }
    if (field.kind == InputKind.document) {
      try {
        final Object? decoded = jsonDecode(value);
        if (decoded is! Json) return 'Expected a JSON object';
        values[id] = decoded;
      } on FormatException catch (e) {
        return 'Invalid JSON at character ${e.offset ?? 0}';
      }
    } else if (field.kind == InputKind.seconds) {
      final number = int.tryParse(value);
      if (number == null || number < 1) return 'Enter a positive whole number';
      values[id] = number;
    } else {
      values[id] = value;
    }
    return null;
  }

  Future<void> submit() async {
    if (busy || !key.currentState!.validate()) return;
    setState(() {
      error = null;
    });
    try {
      final call = widget.form?.submit(Map.of(values)) ?? widget.call;
      final server = widget.controller.session?.serverUrl;
      final target = [
        widget.target,
        parseString(
          values['name'] ??
              values['repo'] ??
              values['url'] ??
              values['id'] ??
              values['serverName'] ??
              parseMap(parseMap(values['document'])['metadata'])['name'],
        ),
        parseString(values['role']),
      ].where((s) => s.isNotEmpty).toSet().join(' • ');
      if (op.mutation) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('${op.title}?'),
            scrollable: true,
            content: Text(
              [
                if (target.isNotEmpty) target,
                ?server,
                if (op.destructive) 'This action cannot be undone.',
                if (op == Op.deleteSet)
                  'Generated applications and their resources may also be deleted.',
                if (op == Op.deleteCertificate)
                  'All matching certificates for this host and type will be removed.',
              ].join('\n\n'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: op.destructive
                    ? FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.error,
                      )
                    : null,
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Confirm'),
              ),
            ],
          ),
        );
        if (!mounted || confirmed != true) return;
      }
      setState(() => busy = true);
      final result = await widget.controller.execute(call);
      if (!mounted) return;
      if (!op.mutation || result.containsKey('token')) {
        widget.onResult(call, result);
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${op.title} completed.')));
        Navigator.pop(context, true);
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final form = widget.form;
    return Form(
      key: key,
      child: SingleChildScrollView(
        padding: kPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.target.isNotEmpty)
              SectionCard(
                child: Text(widget.target, style: theme.textTheme.titleMedium),
              ),
            if (form?.help case final help?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(help, style: theme.textTheme.bodyMedium),
              ),
            if (form != null)
              for (final entry in form.fields.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: _input(entry.key, entry.value),
                ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: op.destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.error,
                    )
                  : null,
              icon: busy
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(toolIcon(op)),
              onPressed: busy ? null : submit,
              label: Text(op.title),
            ),
          ],
        ),
      ),
    );
  }

  Widget _input(String id, Field field) {
    final multiline =
        field.kind == InputKind.document || field.kind == InputKind.archive;
    final secret = field.kind == InputKind.secret;
    return TextFormField(
      initialValue: field.initial,
      readOnly: busy,
      autocorrect: false,
      enableSuggestions: false,
      obscureText: secret,
      enableIMEPersonalizedLearning: false,
      minLines: multiline ? 6 : 1,
      maxLines: multiline ? 18 : 1,
      keyboardType: field.kind == InputKind.seconds
          ? TextInputType.number
          : null,
      style: multiline
          ? const TextStyle(fontFamily: AppFonts.mono, fontSize: 13)
          : null,
      decoration: InputDecoration(
        labelText: '${field.label}${field.optional ? ' (optional)' : ''}',
        hintText: field.hint,
        alignLabelWithHint: true,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
      ),
      validator: (text) => validate(id, field, text),
    );
  }
}
