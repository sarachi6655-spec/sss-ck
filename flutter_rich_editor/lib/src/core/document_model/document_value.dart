import 'package:flutter/foundation.dart';
import 'editor_node.dart';
import 'editor_selection.dart';

/// Represents an immutable snapshot of an editor document.
@immutable
class DocumentValue {
  const DocumentValue({
    required this.nodes,
    this.selection = const EditorSelection.collapsed(0),
    this.schemaVersion = 1,
    this.metadata = const <String, dynamic>{},
  });

  /// The root block nodes that form the document.
  final List<EditorNode> nodes;

  /// The active selection or cursor position.
  final EditorSelection selection;

  /// Schema version for forward/backward compatibility.
  final int schemaVersion;

  /// Document-level metadata (e.g. title, author, created timestamp).
  final Map<String, dynamic> metadata;

  /// Returns an empty document with a single empty paragraph.
  factory DocumentValue.empty() {
    return DocumentValue(
      nodes: <EditorNode>[
        EditorNode.paragraph(id: 'root_0', text: ''),
      ],
      selection: const EditorSelection.collapsed(0),
    );
  }

  /// Returns the combined plain text of all nodes.
  String get plainText {
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < nodes.length; i++) {
      buffer.write(_extractText(nodes[i]));
      if (i < nodes.length - 1) {
        buffer.write('\n');
      }
    }
    return buffer.toString();
  }

  /// Convenience method for plain text extraction.
  String toPlainText() => plainText;

  static final RegExp _htmlTagRegExp = RegExp(r'<[^>]*>');

  static String _extractText(EditorNode node) {
    String raw = '';
    if (node.text.isNotEmpty) {
      raw = node.text;
    } else if (node.children.isNotEmpty) {
      raw = node.children.map(_extractText).join('\t');
    }
    if (raw.contains('<') && raw.contains('>')) {
      return raw.replaceAll(_htmlTagRegExp, '');
    }
    return raw;
  }

  /// Whether the document has no meaningful content.
  ///
  /// Images, videos, embeds, tables, dividers and unknown node types always
  /// count as content. Text blocks count only when they contain visible text
  /// or inline media; blocks holding nothing but whitespace, `&nbsp;` or
  /// `<br>` are treated as blank, however many of them there are.
  bool get isEmpty => !nodes.any(_hasContent);

  bool get isNotEmpty => !isEmpty;

  static const Set<String> _textBlockTypes = <String>{
    'paragraph',
    'heading',
    'list',
    'list_item',
    'blockquote',
    'code_block',
  };

  static final RegExp _inlineMediaRegExp = RegExp(
    r'<(img|video|audio|iframe|object|embed|svg|canvas|oembed)\b',
    caseSensitive: false,
  );

  static final RegExp _blankEntityRegExp = RegExp(
    r'&(nbsp|#160|#xa0|ensp|emsp|thinsp|zwsp|#8203|#x200b);',
    caseSensitive: false,
  );

  static final RegExp _blankCharsRegExp =
      RegExp('[\\s  -​    　﻿]');

  static bool _hasContent(EditorNode node) {
    if (!_textBlockTypes.contains(node.type)) {
      return true;
    }
    if (_textHasContent(node.text)) {
      return true;
    }
    return node.children.any(_hasContent);
  }

  static bool _textHasContent(String text) {
    if (text.isEmpty) return false;
    if (_inlineMediaRegExp.hasMatch(text)) return true;
    final String visible = text
        .replaceAll(_htmlTagRegExp, '')
        .replaceAll(_blankEntityRegExp, '')
        .replaceAll(_blankCharsRegExp, '');
    return visible.isNotEmpty;
  }

  int get length => plainText.length;

  /// Creates a copy with optional property updates.
  DocumentValue copyWith({
    List<EditorNode>? nodes,
    EditorSelection? selection,
    int? schemaVersion,
    Map<String, dynamic>? metadata,
  }) {
    return DocumentValue(
      nodes: nodes != null
          ? List<EditorNode>.from(nodes)
          : List<EditorNode>.from(this.nodes),
      selection: selection ?? this.selection,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      metadata: metadata != null
          ? Map<String, dynamic>.from(metadata)
          : Map<String, dynamic>.from(this.metadata),
    );
  }

  /// Serializes to the versioned canonical JSON tree format.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'schemaVersion': schemaVersion,
      'metadata': metadata,
      'selection': selection.toJson(),
      'nodes': nodes.map((EditorNode n) => n.toJson()).toList(),
    };
  }

  /// Deserializes from canonical JSON. Unknown nodes are preserved gracefully.
  factory DocumentValue.fromJson(Map<String, dynamic> json) {
    final int version = (json['schemaVersion'] as num?)?.toInt() ?? 1;
    final Map<String, dynamic> meta = json['metadata'] != null
        ? Map<String, dynamic>.from(json['metadata'] as Map)
        : const <String, dynamic>{};

    final EditorSelection sel = json['selection'] != null
        ? EditorSelection.fromJson(Map<String, dynamic>.from(json['selection'] as Map))
        : const EditorSelection.collapsed(0);

    final List<dynamic>? rawNodes = json['nodes'] as List<dynamic>?;
    final List<EditorNode> nodeList = rawNodes != null
        ? rawNodes
            .whereType<Map<dynamic, dynamic>>()
            .map((dynamic item) =>
                EditorNode.fromJson(Map<String, dynamic>.from(item as Map)))
            .toList()
        : <EditorNode>[EditorNode.paragraph(id: 'node_0', text: '')];

    return DocumentValue(
      nodes: nodeList.isEmpty
          ? <EditorNode>[EditorNode.paragraph(id: 'node_0', text: '')]
          : nodeList,
      selection: sel,
      schemaVersion: version,
      metadata: meta,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DocumentValue &&
          runtimeType == other.runtimeType &&
          schemaVersion == other.schemaVersion &&
          selection == other.selection &&
          mapEquals(metadata, other.metadata) &&
          listEquals(nodes, other.nodes);

  @override
  int get hashCode => Object.hash(
        schemaVersion,
        selection,
        Object.hashAll(metadata.entries),
        Object.hashAll(nodes),
      );

  @override
  String toString() =>
      'DocumentValue(nodes: ${nodes.length}, selection: $selection, version: $schemaVersion)';
}
