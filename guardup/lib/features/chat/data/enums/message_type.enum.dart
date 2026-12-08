import 'package:freezed_annotation/freezed_annotation.dart';

/// Content of a chat message (`public.message_type`).
enum MessageType {
  @JsonValue('TEXT')
  text('TEXT'),

  @JsonValue('IMAGE')
  image('IMAGE');

  final String apiValue;

  const MessageType(this.apiValue);

  bool get isText => this == MessageType.text;
  bool get isImage => this == MessageType.image;
}
