import 'package:freezed_annotation/freezed_annotation.dart';

/// Content of a chat message (`public.message_type`).
enum MessageType {
  @JsonValue('TEXT')
  text('TEXT'),

  @JsonValue('IMAGE')
  image('IMAGE'),

  @JsonValue('FILE')
  file('FILE'),

  @JsonValue('LOCATION')
  location('LOCATION');

  final String apiValue;

  const MessageType(this.apiValue);

  bool get isText => this == MessageType.text;
  bool get isImage => this == MessageType.image;
  bool get isFile => this == MessageType.file;
  bool get isLocation => this == MessageType.location;
}
