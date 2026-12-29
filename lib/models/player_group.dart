import 'package:my_boardgame_app/models/local_id.dart';

/// An ID for a new group of people.
String newGroupId() => 'group-${newLocalId()}';

/// People who often play together, such as "Friday crew", added to a play
/// in one tap. Members are names, as entered among a play's players.
class PlayerGroup {
  const PlayerGroup({
    required this.id,
    required this.name,
    required this.members,
  });

  factory PlayerGroup.fromJson(Map<String, dynamic> json) => PlayerGroup(
    id: json['id'] as String,
    name: json['name'] as String,
    members: (json['members'] as List<dynamic>).cast<String>(),
  );

  final String id;
  final String name;
  final List<String> members;

  PlayerGroup withMembers(List<String> members) =>
      PlayerGroup(id: id, name: name, members: members);

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'members': members,
  };
}
