
import 'package:hive/hive.dart';

part 'user.g.dart';

@HiveType(typeId: 3)
class User {
  User({required this.username, required this.password});

  @HiveField(0)
  final String username;

  @HiveField(1)
  final String password;
}
