import 'package:freezed_annotation/freezed_annotation.dart';

enum ChatRole {
  @JsonValue('user')
  user('user'),

  @JsonValue('model')
  model('model'),

  @JsonValue('system')
  system('system');

  final String value;
  const ChatRole(this.value);

  bool get isUser => this == ChatRole.user;
  bool get isModel => this == ChatRole.model;
  bool get isSystem => this == ChatRole.system;
}
