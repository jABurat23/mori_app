import 'mori_data_exception.dart';

/// A requested row does not exist.
final class EntityNotFoundException extends MoriDataException {
  const EntityNotFoundException(this.entity, this.id)
    : super('$entity "$id" was not found');

  final String entity;
  final String id;
}
