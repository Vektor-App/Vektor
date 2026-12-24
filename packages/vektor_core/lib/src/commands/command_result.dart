/// The answer to a command.
class CommandResult {
  const CommandResult(this.rev, this.result);

  /// The rev of the user after the command.
  final int rev;

  /// A JSON value; its form depends on the command.
  final Object? result;

  Map<String, Object?> toJson() => {'rev': rev, 'result': result};
}
