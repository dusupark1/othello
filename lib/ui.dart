// ui.dart
//
// Created by Dusu Park on 2026-10-19.
// Copyright © 2026 Dusu Park. All rights reserved.

import 'package:flutter/material.dart';

Widget toolbarButton(String title, VoidCallback? action) => Expanded(
  child: Center(
    child: TextButton(
      onPressed: action,
      style: TextButton.styleFrom(
        foregroundColor: const Color(0xff168bf4),
        disabledForegroundColor: const Color(0xffbdbdbd),
        padding: EdgeInsets.zero,
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          title,
          maxLines: 1,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
        ),
      ),
    ),
  ),
);

Future<int?> showCupertinoStylePicker(
    BuildContext context, {
      required String title,
      required List<String> options,
      required int selected,
    }) => showModalBottomSheet<int>(
  context: context,
  builder: (context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(title: Text(title)),
        for (var i = 0; i < options.length; i++)
          ListTile(
            title: Text(options[i]),
            trailing: selected == i ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(context, i),
          ),
        ListTile(
          title: const Text('Cancel'),
          onTap: () => Navigator.pop(context),
        ),
      ],
    ),
  ),
);
