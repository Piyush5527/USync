import 'package:flutter/foundation.dart';

const maxListTitleLength = 80;
const maxItemLength = 200;

enum ListAccess {
  view('View only'),
  edit('Can edit');

  const ListAccess(this.label);

  final String label;
}

/// A checklist. Private until its owner shares it with a room, whose members
/// can then see it.
@immutable
class TodoList {
  const TodoList({
    required this.id,
    required this.title,
    required this.ownerUid,
    required this.ownerName,
    required this.createdAt,
    required this.updatedAt,
    this.roomId,
    this.defaultAccess = ListAccess.view,
    this.access = const {},
  });

  final String id;
  final String title;
  final String ownerUid;
  final String ownerName;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Null while private.
  final String? roomId;

  /// For members without their own entry in [access].
  final ListAccess defaultAccess;
  final Map<String, ListAccess> access;

  bool get isShared => roomId != null;

  /// The owner can always edit. Callers check room membership first.
  ListAccess accessOf(String uid) =>
      uid == ownerUid ? ListAccess.edit : access[uid] ?? defaultAccess;

  TodoList renamed(String value, DateTime at) => TodoList(
        id: id,
        title: value,
        ownerUid: ownerUid,
        ownerName: ownerName,
        createdAt: createdAt,
        updatedAt: at,
        roomId: roomId,
        defaultAccess: defaultAccess,
        access: access,
      );

  TodoList shared({
    required String? roomId,
    required ListAccess defaultAccess,
    required Map<String, ListAccess> access,
    required DateTime at,
  }) =>
      TodoList(
        id: id,
        title: title,
        ownerUid: ownerUid,
        ownerName: ownerName,
        createdAt: createdAt,
        updatedAt: at,
        roomId: roomId,
        defaultAccess: defaultAccess,
        access: roomId == null ? const {} : access,
      );
}

@immutable
class TodoItem {
  const TodoItem({
    required this.id,
    required this.text,
    required this.done,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String text;
  final bool done;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  TodoItem copyWith({String? text, bool? done, required DateTime at}) =>
      TodoItem(
        id: id,
        text: text ?? this.text,
        done: done ?? this.done,
        createdBy: createdBy,
        createdAt: createdAt,
        updatedAt: at,
      );
}
