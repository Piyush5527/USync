const maxRoomNameLength = 60;

enum RoomNameError { required, tooLong }

RoomNameError? validateRoomName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return RoomNameError.required;
  if (trimmed.length > maxRoomNameLength) return RoomNameError.tooLong;
  return null;
}
